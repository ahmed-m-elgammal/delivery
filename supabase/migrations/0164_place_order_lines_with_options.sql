-- 0164: the line resolver learns options.
--
-- place_order_lines is the one place a client line becomes a live catalog row
-- with its price (0035). quote_cart and place_order both resolve through it, so
-- a fee, a total and an order line cannot drift. Options go in here and
-- nowhere else: unit_price is the variant price plus what the selection adds,
-- and the selection is judged by option_selection (0163).
--
-- Two lines of the same variant with different choices are two lines. The
-- grouping key is therefore (variant_id, option ids), sorted, so the same
-- choices tapped in a different order are still one line.
--
-- The out columns gained option_ids, options and options_error. options_error
-- is the refusal the caller has to raise: place_order answers it with
-- place_order:options_invalid or place_order:option_unavailable, and
-- quote_cart with its own code. Nothing here decides the message, because the
-- function is also the one an old client reaches with no options at all.

-- One resolved line, as a named type, so place_order can turn its snapshot back
-- into rows with one jsonb_populate_recordset instead of repeating this column
-- list eight times. The field names must stay identical to the out columns of
-- place_order_lines.
do $type$ begin
  if not exists (select 1 from pg_type where typname = 'order_line_row') then
    create type order_line_row as (
      variant_id uuid, qty int, note text, first_pos int,
      item_id uuid, item_name jsonb, variant_label jsonb, unit_price bigint,
      vendor_id uuid, delivery_mode text, commission_pct_override numeric,
      found boolean, available boolean, vendor_active boolean, by_weight boolean,
      option_ids uuid[], options jsonb, options_error text);
  end if;
end $type$;

-- the out columns changed, so the old signature has to go first
drop function if exists place_order_lines(jsonb);

create or replace function place_order_lines(p_lines jsonb)
returns table (
  variant_id uuid, qty int, note text, first_pos int,
  item_id uuid, item_name jsonb, variant_label jsonb, unit_price bigint,
  vendor_id uuid, delivery_mode text, commission_pct_override numeric,
  found boolean, available boolean, vendor_active boolean, by_weight boolean,
  option_ids uuid[], options jsonb, options_error text)
language sql stable security definer set search_path = public, pg_temp as $$
  select l.variant_id, l.qty, l.note, l.first_pos,
         i.id, i.name, iv.label,
         iv.price + coalesce((x.s ->> 'options_total')::bigint, 0),
         v.id, v.delivery_mode, v.commission_pct_override,
         (iv.id is not null and i.id is not null),
         coalesce(iv.is_available and i.is_available and i.deleted_at is null, false),
         coalesce(v.status = 'active', false),
         coalesce(i.sold_by_weight, false),
         l.option_ids,
         coalesce(x.s -> 'options', '[]'::jsonb),
         case when (x.s ->> 'ok')::boolean then null else (x.s ->> 'code') end
    from (
      select (e.value ->> 'variant_id')::uuid as variant_id,
             sum((e.value ->> 'quantity')::int)::int as qty,
             string_agg(distinct nullif(btrim(e.value ->> 'note'), ''), ' / '
                        order by nullif(btrim(e.value ->> 'note'), '')) as note,
             min(e.ordinality)::int as first_pos,
             option_ids_of(e.value -> 'options') as option_ids
        from jsonb_array_elements(p_lines) with ordinality e(value, ordinality)
       group by 1, 5) l
    left join item_variants iv on iv.id = l.variant_id
    left join items i on i.id = iv.item_id
    left join vendors v on v.id = i.vendor_id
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
