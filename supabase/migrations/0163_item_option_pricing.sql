-- 0163: a menu item can be sold with choices, and the server prices them.
--
-- Flow 1.4 (Ali, 12 Dec 2026). The option tables have existed since 0004 and
-- nothing read them; there was no product detail screen and a menu row added
-- the item straight to the cart. This migration is the money half: one place
-- resolves a configured line, so the cart, the order and the item page can
-- never disagree about what a selection costs.
--
-- Reading the schema, since the spec never defined options (tasks.md 1.9):
--   * options.price is an ADD-ON to the variant price, never a replacement.
--     The column is `check (price >= 0)`, so a choice can cost more or nothing,
--     never less; the variant carries the base price (0004:36-49).
--   * option_variant_prices overrides that add-on for one variant
--     (0004:96-101), so "extra cheese" can cost more on a large pizza.
--   * option_groups.kind 'choice' is one answer, 'extra' is any number, and
--     min_select/max_select are the vendor's bounds (0004:62-73).
-- If Ali decides sizes should be an option group instead of a variant, only
-- option_selection changes; nothing else here knows what a "size" is.
--
-- order_items.options records what was chosen, as a snapshot: the option id,
-- its name in both languages, and the add-on the customer was charged. A later
-- price change or a deleted option never rewrites a placed order.

alter table order_items
  add column if not exists options jsonb not null default '[]'::jsonb;

alter table order_items
  drop constraint if exists order_items_options_is_array;
alter table order_items
  add constraint order_items_options_is_array check (jsonb_typeof(options) = 'array');

comment on column order_items.options is
  'What the customer chose for this line: [{id, name{ar,en}, price, group_id, group_name{ar,en}}]. Snapshot at order time; empty for a plain line.';

-- The option ids a client sent for one line, sorted so two lines of the same
-- variant with the same choices are the same line whichever order they were
-- tapped in. Duplicates are kept: they are refused, not silently merged.
create or replace function option_ids_of(p_options jsonb) returns uuid[]
language plpgsql immutable set search_path = public, pg_temp as $$
declare
  v_ids uuid[] := '{}';
  v_item jsonb;
  v_text text;
begin
  if p_options is null then return v_ids; end if;
  if jsonb_typeof(p_options) <> 'array' then
    -- a shape this function cannot read must not price the line without it
    raise exception using errcode = 'P0001', message = 'place_order:invalid_lines';
  end if;
  for v_item in select * from jsonb_array_elements(p_options) loop
    if jsonb_typeof(v_item) <> 'string' then
      raise exception using errcode = 'P0001', message = 'place_order:invalid_lines';
    end if;
    v_text := v_item #>> '{}';
    if v_text !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      raise exception using errcode = 'P0001', message = 'place_order:invalid_lines';
    end if;
    v_ids := v_ids || v_text::uuid;
  end loop;
  return array(select unnest(v_ids) order by 1);
end $$;

-- ONE resolution of a configured line: which options the item offers, whether
-- the selection is legal, and what it adds. Every price of an option line in
-- the app comes from here, through place_order_lines or price_item_line.
--
-- Answers {ok, code} instead of raising, because place_order_lines resolves
-- many lines at once and the order function decides how to refuse. Internal:
-- the client-facing door is price_item_line.
create or replace function option_selection(p_variant_id uuid, p_option_ids uuid[])
returns jsonb
language plpgsql stable set search_path = public, pg_temp as $$
declare
  v_ids uuid[] := coalesce(p_option_ids, '{}');
  v_item uuid;
  v_base bigint;
  v_vendor uuid;
  v_available boolean;
  v_options jsonb := '[]'::jsonb;
  v_total bigint := 0;
  v_g record;
begin
  select iv.item_id, iv.price, i.vendor_id,
         coalesce(iv.is_available and i.is_available, false)
    into v_item, v_base, v_vendor, v_available
    from item_variants iv
    join items i on i.id = iv.item_id
   where iv.id = p_variant_id and i.deleted_at is null;
  if not found then
    return jsonb_build_object('ok', false, 'code', 'variant_not_found');
  end if;

  -- the same option twice is a client bug, and charging it twice is worse
  if (select count(*) from unnest(v_ids) u) <> (select count(distinct u) from unnest(v_ids) u) then
    return jsonb_build_object('ok', false, 'code', 'option_duplicate');
  end if;

  -- every chosen option must be one this item offers
  if exists (
    select 1 from unnest(v_ids) u(id)
     where not exists (
       select 1
         from options o
         join option_groups g on g.id = o.group_id
         join item_option_groups iog on iog.group_id = g.id
        where o.id = u.id and iog.item_id = v_item)
  ) then
    return jsonb_build_object('ok', false, 'code', 'option_unknown');
  end if;

  if exists (select 1 from options o where o.id = any (v_ids) and not o.is_available) then
    return jsonb_build_object('ok', false, 'code', 'option_unavailable');
  end if;

  -- the vendor's bounds, per group the item offers. A 'choice' group is one
  -- answer even when its max_select was left open.
  for v_g in
    select g.id, g.kind, g.min_select, g.max_select,
           (select count(*) from options o
             where o.group_id = g.id and o.id = any (v_ids)) as chosen
      from option_groups g
      join item_option_groups iog on iog.group_id = g.id
     where iog.item_id = v_item
  loop
    if v_g.chosen < coalesce(v_g.min_select, 0) then
      return jsonb_build_object('ok', false, 'code', 'group_min', 'group_id', v_g.id);
    end if;
    if v_g.chosen > least(coalesce(v_g.max_select, 2147483647),
                          case when v_g.kind = 'choice' then 1 else 2147483647 end) then
      return jsonb_build_object('ok', false, 'code', 'group_max', 'group_id', v_g.id);
    end if;
  end loop;

  select coalesce(jsonb_agg(jsonb_build_object(
             'id', o.id,
             'name', o.name,
             'price', coalesce(ovp.price, o.price),
             'group_id', g.id,
             'group_name', g.name)
           order by iog.sort_order, o.sort_order, o.id), '[]'::jsonb),
         coalesce(sum(coalesce(ovp.price, o.price)), 0)
    into v_options, v_total
    from unnest(v_ids) u(id)
    join options o on o.id = u.id
    join option_groups g on g.id = o.group_id
    join item_option_groups iog on iog.group_id = g.id and iog.item_id = v_item
    left join option_variant_prices ovp
           on ovp.option_id = o.id and ovp.variant_id = p_variant_id;

  return jsonb_build_object(
    'ok', true,
    'code', null,
    'variant_id', p_variant_id,
    'item_id', v_item,
    'vendor_id', v_vendor,
    'available', v_available,
    'base_price', v_base,
    'options_total', v_total,
    'unit_price', v_base + v_total,
    'options', v_options);
end $$;

-- What the item page asks for: the price of the line as it is configured right
-- now. The app renders this figure and never adds an option to a price itself.
-- The item and variant names ride along so the screen needs one call, not two.
create or replace function price_item_line(
  p_variant_id uuid,
  p_option_ids uuid[] default '{}',
  p_quantity int default 1
) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v jsonb;
  v_name jsonb;
  v_label jsonb;
  v_sold_by_weight boolean;
begin
  if p_variant_id is null then
    raise exception using errcode = 'P0001', message = 'price_item_line:invalid_lines';
  end if;
  -- definer so it can reach the internal resolver; the visibility check below
  -- is what stops it answering about a draft vendor or a deleted item
  if not catalog_variant_visible(p_variant_id) then
    raise exception using errcode = 'P0001', message = 'price_item_line:item_not_found';
  end if;
  v := option_selection(p_variant_id, p_option_ids);
  if not (v ->> 'ok')::boolean then
    raise exception using errcode = 'P0001',
      message = 'price_item_line:' || (v ->> 'code');
  end if;
  select i.name, iv.label, coalesce(i.sold_by_weight, false)
    into v_name, v_label, v_sold_by_weight
    from item_variants iv join items i on i.id = iv.item_id
   where iv.id = p_variant_id;
  -- the quantity is the server's too: the screen shows what the line costs, and
  -- multiplying is the server's job, not the app's
  return v || jsonb_build_object(
    'item_name', v_name,
    'variant_label', v_label,
    'sold_by_weight', v_sold_by_weight,
    'quantity', greatest(coalesce(p_quantity, 1), 1),
    'line_total', (v ->> 'unit_price')::bigint * greatest(coalesce(p_quantity, 1), 1));
end $$;

revoke all on function option_ids_of(jsonb) from public;
revoke all on function option_selection(uuid, uuid[]) from public;
revoke all on function price_item_line(uuid, uuid[], int) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on function option_ids_of(jsonb) from anon;
    revoke all on function option_selection(uuid, uuid[]) from anon;
    grant execute on function price_item_line(uuid, uuid[], int) to anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke all on function option_ids_of(jsonb) from authenticated;
    revoke all on function option_selection(uuid, uuid[]) from authenticated;
    grant execute on function price_item_line(uuid, uuid[], int) to authenticated;
  end if;
end $grants$;
