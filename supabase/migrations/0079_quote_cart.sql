-- 0079: the cart's own quote (Ali, 5 Dec). The cart shows the delivery fee from
-- the vendor card, and that fee is base_delivery_fee: exact in flat mode, wrong
-- the moment an admin switches delivery_fee_mode to per_distance. quote_cart
-- answers with the number place_order will charge, built the same way, so the
-- cart and the order cannot disagree.
--
-- Prices only: no promo (price_cart_promo prices a code), no order, no writes.
-- Lines are resolved through place_order_lines, the same function place_order
-- uses, so unit prices and availability cannot drift either.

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
  -- price, whether it can be sold, and its vendor
  for v_r in select * from place_order_lines(p_lines) loop
    if not v_r.found or not v_r.available or not v_r.vendor_active then
      raise exception using errcode = 'P0001', message = 'quote_cart:item_unavailable';
    end if;
    if not (v_r.vendor_id = any (v_vendors)) then
      v_vendors := v_vendors || v_r.vendor_id;
    end if;
  end loop;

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

  select coalesce(sum(unit_price * qty), 0) into v_items
    from place_order_lines(p_lines);

  return jsonb_build_object(
    'items_total', v_items,
    'delivery_fee', (v_fee ->> 'fee_piasters')::bigint,
    'total', v_items + (v_fee ->> 'fee_piasters')::bigint,
    'mode', v_fee ->> 'mode',
    'out_of_range', (v_fee ->> 'out_of_range')::boolean,
    'vendor_count', coalesce(array_length(v_vendors, 1), 0),
    'legs', v_legs);
end;
$$;

revoke all on function quote_cart(uuid, jsonb, text) from public;
grant execute on function quote_cart(uuid, jsonb, text) to authenticated;
