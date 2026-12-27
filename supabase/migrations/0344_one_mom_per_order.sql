-- 0344: one mom per order, and her bag shares with nobody.
--
-- Ali's decision, 26 Dec 2026, answering the open question the plan left: a home
-- kitchen's cart cannot hold another shop, and another shop's cart cannot hold
-- her. The plan offered "mom plus a restaurant, all scheduled" as an option; he
-- chose mom alone, which is also the only shape the fee, the release clock and
-- the board can carry today.
--
-- The rule is refused in three places, each for its own reason:
--   * quote_cart, so the cart says so before checkout and the customer is not
--     walked to the end of a flow that will fail;
--   * a trigger on order_parts, which is where every writer ends up - place_order
--     today, and anything added later cannot skip it;
--   * the app's cart, which does not offer to add a second shop to her bag.
--
-- vendor_is_home_kitchen is the type check in one place; 0343's
-- vendor_hides_place is the place rule and stays as it is.

create or replace function vendor_is_home_kitchen(p_vendor_id uuid)
returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from vendors v
                  where v.id = p_vendor_id and v.type_code = 'home_kitchen')
$$;
comment on function vendor_is_home_kitchen(uuid) is
  'True for a home kitchen (0342). One mom per order and no pickup: 0344.';

revoke execute on function vendor_is_home_kitchen(uuid) from public;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke execute on function vendor_is_home_kitchen(uuid) from anon';
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'revoke execute on function vendor_is_home_kitchen(uuid) from authenticated';
  end if;
end $g$;

-- the placement rule, at the row
create or replace function a_home_kitchen_orders_alone() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_mine boolean := vendor_is_home_kitchen(new.vendor_id);
begin
  if v_mine then
    if exists (select 1 from order_parts p
                where p.order_id = new.order_id and p.vendor_id <> new.vendor_id) then
      raise exception using errcode = 'P0001',
        message = 'place_order:one_home_kitchen';
    end if;
  elsif exists (select 1 from order_parts p
                 where p.order_id = new.order_id and p.vendor_id <> new.vendor_id
                   and vendor_is_home_kitchen(p.vendor_id)) then
    raise exception using errcode = 'P0001',
      message = 'place_order:one_home_kitchen';
  end if;
  return new;
end;
$$;
comment on function a_home_kitchen_orders_alone() is
  'Refuses a second vendor on an order that holds a home kitchen, and a home kitchen on an order that holds any other vendor (0344).';

drop trigger if exists order_parts_home_kitchen_alone on order_parts;
create trigger order_parts_home_kitchen_alone
  before insert on order_parts
  for each row execute function a_home_kitchen_orders_alone();

revoke execute on function a_home_kitchen_orders_alone() from public;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke execute on function a_home_kitchen_orders_alone() from anon';
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'revoke execute on function a_home_kitchen_orders_alone() from authenticated';
  end if;
end $g$;

-- the quote, so the cart says it first
create or replace function quote_cart(
  p_address_id uuid,
  p_lines jsonb,
  p_fulfilment text default 'delivery'
) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_pickup boolean := coalesce(p_fulfilment, 'delivery') = 'pickup';
  v_addr addresses%rowtype;
  v_vendors uuid[] := '{}';
  v_legs jsonb := '[]'::jsonb;
  v_branch vendor_branches%rowtype;
  v_prev_branch uuid;
  v_need_distance boolean;
  v_dist numeric;
  v_gap numeric;
  v_fee jsonb;
  v_items bigint;
  v_r record;
  v_vendor uuid;
  v_rows jsonb := '[]'::jsonb;
begin
  if v_uid is null then
    -- a guest cannot order (rules-v1), so there is nothing to quote for
    raise exception using errcode = 'P0001', message = 'quote_cart:not_signed_in';
  end if;
  if p_fulfilment is not null and p_fulfilment not in ('delivery', 'pickup') then
    raise exception using errcode = 'P0001', message = 'quote_cart:invalid_fulfilment';
  end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array'
     or jsonb_array_length(p_lines) = 0 then
    raise exception using errcode = 'P0001', message = 'quote_cart:invalid_lines';
  end if;

  -- the same resolution place_order uses: one row per variant, with the live
  -- price, whether it can be sold, and its vendor. A malformed line is the
  -- cart's own refusal, not place_order's: the resolver raises
  -- place_order:invalid_lines for a shape it cannot read, and a quote that
  -- answered with another function's code would send the customer to the wrong
  -- sentence.
  --
  -- Resolved once, in cart order, and every number below comes from these rows:
  -- the checks, the vendor legs, the items total and the lines array. One quote
  -- used to resolve the cart three times, and each resolution prices every line
  -- through option_selection.
  begin
    select coalesce(jsonb_agg(to_jsonb(l) order by l.first_pos), '[]'::jsonb)
      into v_rows
      from place_order_lines(p_lines) l;
  exception when others then
    if sqlerrm like 'place_order:%' then
      raise exception using errcode = 'P0001', message = 'quote_cart:invalid_lines';
    end if;
    raise;
  end;

  for v_r in
    select r.*
      from jsonb_array_elements(v_rows) with ordinality as e(value, pos),
           lateral jsonb_to_recordset(jsonb_build_array(e.value)) as r(
             variant_id uuid, qty int, item_id uuid, item_name jsonb,
             variant_label jsonb, unit_price bigint, vendor_id uuid,
             found boolean, available boolean, vendor_active boolean,
             options jsonb, options_error text)
     order by e.pos
  loop
    if not v_r.found or not v_r.available or not v_r.vendor_active then
      raise exception using errcode = 'P0001', message = 'quote_cart:item_unavailable';
    end if;
    -- a selection the item does not sell is not a menu that moved; it is a
    -- cart the customer has to fix (0163, 0164)
    if v_r.options_error is not null then
      raise exception using errcode = 'P0001',
        message = 'quote_cart:' || case when v_r.options_error = 'option_unavailable'
                                         then 'option_unavailable' else 'options_invalid' end;
    end if;
    if not (v_r.vendor_id = any (v_vendors)) then
      v_vendors := v_vendors || v_r.vendor_id;
    end if;
  end loop;

  -- Ali's rule, 26 Dec 2026: one mom per order, and her bag shares with no
  -- other shop. A cart holding a home kitchen and anything else is refused
  -- here, before the customer reaches checkout, and again by the trigger on
  -- order_parts when it is placed.
  if coalesce(array_length(v_vendors, 1), 0) > 1
     and exists (select 1 from unnest(v_vendors) as v
                  where vendor_is_home_kitchen(v)) then
    raise exception using errcode = 'P0001',
      message = 'quote_cart:one_home_kitchen';
  end if;

  if not v_pickup then
    -- the address the order will go to: the one asked for, else the customer's
    -- default, so the cart can quote before checkout picks an address
    select * into v_addr
      from addresses a
     where a.id = coalesce(p_address_id,
             (select d.id from addresses d
               where d.user_id = v_uid and d.deleted_at is null
               order by d.is_default desc, d.created_at desc limit 1))
       and a.user_id = v_uid
       and a.deleted_at is null;
    if not found then
      raise exception using errcode = 'P0001', message = 'quote_cart:no_address';
    end if;
  end if;

  -- the fee legs, one per vendor in cart order, exactly as place_order builds
  -- them. Distances are read only when a setting makes them matter.
  v_need_distance := not v_pickup and (
                     coalesce(setting_text('delivery_fee_mode'), 'flat') = 'per_distance'
                     or setting_num('delivery_range_km') is not null);
  foreach v_vendor in array v_vendors loop
    select * into v_branch from vendor_branches
     where vendor_id = v_vendor and is_active order by created_at, id limit 1;
    if not found then
      raise exception using errcode = 'P0001', message = 'quote_cart:vendor_unavailable';
    end if;
    v_dist := 0;
    v_gap := null;
    if v_need_distance then
      if v_addr.location is null or v_branch.location is null then
        raise exception using errcode = 'P0001', message = 'quote_cart:no_location';
      end if;
      v_dist := st_distance(v_branch.location, v_addr.location) / 1000.0;
      if v_prev_branch is not null then
        select st_distance(a.location, b.location) / 1000.0 into v_gap
          from vendor_branches a, vendor_branches b
         where a.id = v_prev_branch and b.id = v_branch.id;
      end if;
      v_prev_branch := v_branch.id;
    end if;
    v_legs := v_legs || jsonb_build_array(
      jsonb_build_object('distance_km', v_dist, 'gap_km', v_gap));
  end loop;

  if v_pickup then
    -- nothing is delivered, so there is no fee and no distance is read (0045)
    v_fee := jsonb_build_object('fee_piasters', 0, 'formula', null,
                                'out_of_range', false, 'mode', 'flat');
  else
    v_fee := calc_delivery_fee(v_legs);
  end if;

  -- the same rows again, summed: no second resolution
  select coalesce(sum((e.value ->> 'unit_price')::bigint
                      * (e.value ->> 'qty')::int), 0)
    into v_items
    from jsonb_array_elements(v_rows) e;

  return jsonb_build_object(
    'items_total', v_items,
    'delivery_fee', (v_fee ->> 'fee_piasters')::bigint,
    'total', v_items + (v_fee ->> 'fee_piasters')::bigint,
    'mode', v_fee ->> 'mode',
    'out_of_range', (v_fee ->> 'out_of_range')::boolean,
    'vendor_count', coalesce(array_length(v_vendors, 1), 0),
    'legs', v_legs,
    -- the same resolution the total above is summed from, line by line, so a
    -- screen can show what the server charged for each line instead of adding
    -- its own numbers up (asked for by the cart-total flow that lands next)
    'lines', (select coalesce(jsonb_agg(jsonb_build_object(
                       'variant_id', e.value -> 'variant_id',
                       'item_id', e.value -> 'item_id',
                       'name', e.value -> 'item_name',
                       'variant_label', e.value -> 'variant_label',
                       'quantity', (e.value ->> 'qty')::int,
                       'unit_price', (e.value ->> 'unit_price')::bigint,
                       'line_total', (e.value ->> 'unit_price')::bigint
                                     * (e.value ->> 'qty')::int,
                       'options', e.value -> 'options')
                     order by e.pos), '[]'::jsonb)
                from jsonb_array_elements(v_rows) with ordinality as e(value, pos)));
end;
$$;

revoke execute on function quote_cart(uuid, jsonb, text) from public;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'grant execute on function quote_cart(uuid, jsonb, text) to authenticated';
  end if;
end $g$;
