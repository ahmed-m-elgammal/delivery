-- 0369: one resolved line, weighed or not.
--
-- The defect (production audit, 28 Dec 2026): a supermarket cannot sell by the
-- kilo. The catalog drops every sold-by-weight item, and a weighed line that
-- reaches the server is refused whole (place_order:weight_item_not_supported)
-- with nothing said to the customer. The schema already carries the columns -
-- items.sold_by_weight, items.price_per_kg, weight_options(item_id, grams),
-- order_items.ordered_grams - and nothing read them.
--
-- This file is the one resolution every price comes from. place_order_lines
-- already turns a client line into a live catalog row with its price; it now
-- knows the one other way an item is priced:
--
--   * a line for a sold-by-weight item carries weight_option_id, one of the
--     amounts the vendor offers. The app never sends grams and never sends a
--     price: the amount is a row the vendor wrote, and the price is arithmetic
--     on the vendor's kilo price, so a phone cannot invent either.
--   * unit_price is price_per_kg x grams / 1000, rounded half up once, which is
--     rules-v1 section 10's example: 4500/kg at 3000 g is 13500.
--   * ordered_grams is the amount times the quantity, so two 500 g bags are a
--     kilo on the order line.
--   * a weighed line that cannot be priced says why in a code the app can turn
--     into a sentence in both languages, and it is answered here rather than in
--     one caller: weight_price_missing (the shop set no price per kilo),
--     weight_amount_required (the line named no amount) or
--     weight_amount_invalid (the amount is not one this item sells).
--
-- A plain line is priced exactly as it was: the variant's price plus what the
-- choices add (0165). Nothing else about the resolution changes - the same
-- grouping, the same cart order, the same rows - so the quote, the order and
-- the item page keep reading one function.

-- The resolved line, as a named type: place_order turns a snapshot of it back
-- into rows with jsonb_populate_recordset, so the field names here must stay
-- identical to the out columns below.
alter type order_line_row add attribute weight_option_id uuid;
alter type order_line_row add attribute ordered_grams int;
alter type order_line_row add attribute price_per_kg bigint;
alter type order_line_row add attribute weight_error text;

-- The amount a line names, read strictly: a value that is not a uuid is a
-- malformed line (place_order:invalid_lines, the same answer option_ids_of
-- gives), never a silent zero.
create or replace function weight_option_of(p_line jsonb) returns uuid
language plpgsql immutable set search_path = public, pg_temp as $$
declare
  v text := btrim(coalesce(p_line ->> 'weight_option_id', ''));
begin
  if v = '' then return null; end if;
  if v !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    raise exception using errcode = 'P0001', message = 'place_order:invalid_lines';
  end if;
  return v::uuid;
end $$;

revoke all on function weight_option_of(jsonb) from public;

-- the out columns changed, so the old signature has to go first
drop function if exists place_order_lines(jsonb);

create or replace function place_order_lines(p_lines jsonb)
returns table (
  variant_id uuid, qty int, note text, first_pos int,
  item_id uuid, item_name jsonb, variant_label jsonb, unit_price bigint,
  vendor_id uuid, delivery_mode text, commission_pct_override numeric,
  found boolean, available boolean, vendor_active boolean, by_weight boolean,
  option_ids uuid[], options jsonb, options_error text,
  weight_option_id uuid, ordered_grams int, price_per_kg bigint, weight_error text)
language sql stable security definer set search_path = public, pg_temp as $$
  select l.variant_id, l.qty, l.note, l.first_pos,
         i.id, i.name, iv.label,
         -- a weighed line is priced by the amount, a plain one by the variant
         case when coalesce(i.sold_by_weight, false)
              -- a kilo price of zero is no price: items allows >= 0, so the
              -- resolver refuses it rather than giving the food away
              then case when coalesce(i.price_per_kg, 0) <= 0 then 0
                        else (i.price_per_kg * w.grams + 500) / 1000 end
              else iv.price + coalesce((x.s ->> 'options_total')::bigint, 0) end,
         v.id, v.delivery_mode, v.commission_pct_override,
         (iv.id is not null and i.id is not null),
         coalesce(iv.is_available and i.is_available and i.deleted_at is null, false),
         coalesce(v.status = 'active', false),
         coalesce(i.sold_by_weight, false),
         l.option_ids,
         coalesce(x.s -> 'options', '[]'::jsonb),
         case when (x.s ->> 'ok')::boolean then null else (x.s ->> 'code') end,
         l.weight_option_id,
         case when coalesce(i.sold_by_weight, false) then w.grams * l.qty end,
         i.price_per_kg,
         case when coalesce(i.sold_by_weight, false) then
                case when coalesce(i.price_per_kg, 0) <= 0 then 'weight_price_missing'
                     when l.weight_option_id is null then 'weight_amount_required'
                     when w.id is null then 'weight_amount_invalid'
                     else null end
              end
    from (
      select (e.value ->> 'variant_id')::uuid as variant_id,
             sum((e.value ->> 'quantity')::int)::int as qty,
             string_agg(distinct nullif(btrim(e.value ->> 'note'), ''), ' / '
                        order by nullif(btrim(e.value ->> 'note'), '')) as note,
             min(e.ordinality)::int as first_pos,
             option_ids_of(e.value -> 'options') as option_ids,
             -- two amounts of one item are two lines; the same amount twice is
             -- one line, exactly as two selections of one variant are
             weight_option_of(e.value) as weight_option_id
        from jsonb_array_elements(p_lines) with ordinality e(value, ordinality)
       group by 1, 5, 6) l
    left join item_variants iv on iv.id = l.variant_id
    left join items i on i.id = iv.item_id
    left join vendors v on v.id = i.vendor_id
    -- the amount has to be one of this item's own, or the line is not sellable
    left join weight_options w on w.id = l.weight_option_id and w.item_id = i.id
    cross join lateral (
      select option_selection(l.variant_id, l.option_ids) as s) x
   -- cart order, always: the fee legs are measured from the previous leg, so a
   -- different row order is a different delivery fee for the same cart
   order by l.first_pos
$$;

revoke execute on function place_order_lines(jsonb) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function place_order_lines(jsonb) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function place_order_lines(jsonb) from authenticated;
  end if;
end $grants$;
