-- 0119: a part with nothing to prepare is accepted at placement (Q14, Q48, Q49).
-- rules-v1 section 5 item 7 [AGREED]: the vendor accepts an order that needs
-- preparation, one that needs none starts at placement (Q48 per product, Q49 a
-- mixed part waits). The column records the answer each part was placed with,
-- the step lets the system set accepted (0026 refuses a role the step does not
-- name; the event's actor_id stays null), and place_order accepts. The cancel
-- window is 0120 (Q35) and dispatch 0121.

alter table order_parts
  add column needs_preparation boolean not null default true;

comment on column order_parts.needs_preparation is
  'Whether the products in this part needed preparation (0119). Default true keeps every other writer waiting for the vendor, as before.';

-- 0026 refuses an event whose role the step does not name
update status_steps
   set set_by_roles = array_append(set_by_roles, 'system')
 where code = 'accepted'
   and not ('system' = any (set_by_roles));

CREATE OR REPLACE FUNCTION public.place_order(p_address_id uuid, p_lines jsonb, p_promo_code text DEFAULT NULL::text, p_fulfilment text DEFAULT 'delivery'::text, p_idempotency_key text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_user users%rowtype;
  v_addr addresses%rowtype;
  v_r record;
  v_vendor uuid;
  v_vendors uuid[] := '{}';
  v_branch vendor_branches%rowtype;
  v_legs jsonb := '[]'::jsonb;
  v_prev_branch uuid;
  v_need_distance boolean;
  v_dist numeric;
  v_gap numeric;
  v_fee jsonb;
  v_prev_fee bigint := 0;
  v_step_fee bigint;
  v_items_total bigint;
  v_order uuid;
  v_part uuid;
  v_mode text;
  v_n int;
  v_i int := 0;
  v_cancel_min numeric := coalesce(setting_num('cancel_window_min'), 5);
  v_promo jsonb;
  v_lines jsonb;
  v_pickup boolean;
  v_key text;
  v_prep_vendors uuid[];
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'place_order:not_signed_in';
  end if;
  -- A retried checkout lands on the order it already placed. This is the first
  -- thing the function does, before any validation and before any write: a
  -- retry answers even if the address or the profile changed since, and the
  -- loser of a simultaneous pair must not redeem a promo or write a ledger row
  -- on its way out. The insert IS the decision, not a read-then-write: the
  -- primary key lets exactly one of two simultaneous calls insert, and the
  -- other blocks on the index until the winner commits, then returns its order.
  v_key := nullif(btrim(coalesce(p_idempotency_key, '')), '');
  if v_key is not null then
    if length(v_key) > 100 then
      raise exception using errcode = 'P0001',
        message = 'place_order:invalid_idempotency_key';
    end if;
    v_order := gen_random_uuid();
    insert into order_requests (customer_id, idempotency_key, order_id)
    values (v_uid, v_key, v_order)
    on conflict (customer_id, idempotency_key) do nothing;
    if not found then
      select order_id into v_order from order_requests
       where customer_id = v_uid and idempotency_key = v_key;
      return v_order;
    end if;
  end if;
  select * into v_user from users where id = v_uid and deleted_at is null;
  if not found or not v_user.profile_complete then
    raise exception using errcode = 'P0001', message = 'place_order:profile_incomplete';
  end if;
  if v_user.is_blocked then
    raise exception using errcode = 'P0001', message = 'place_order:blocked';
  end if;
  -- Q23: the customer's debt must be settled before the next order
  if coalesce((select sum(amount) from ledger_entries
                where account_type = 'customer' and account_id = v_uid), 0) > 0 then
    raise exception using errcode = 'P0001', message = 'place_order:outstanding_debt';
  end if;
  -- pickup has no address (rules-v1 section 9): the customer collects
  if p_fulfilment not in ('delivery', 'pickup') then
    raise exception using errcode = 'P0001', message = 'place_order:invalid_fulfilment';
  end if;
  v_pickup := p_fulfilment = 'pickup';
  if not v_pickup then
    select * into v_addr from addresses
     where id = p_address_id and user_id = v_uid and deleted_at is null;
    if not found then
      raise exception using errcode = 'P0001', message = 'place_order:address_not_found';
    end if;
  end if;

  -- shape: a non-empty array of {variant_id, quantity 1..100, note?}. The
  -- cap of 100 is a technical guard, not a business limit.
  begin
    if jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0
       or jsonb_array_length(p_lines) > 200 then
      raise exception 'shape';
    end if;
    perform 1 from jsonb_array_elements(p_lines) e
     where coalesce((e ->> 'quantity')::int, 0) not between 1 and 100
        or (e ->> 'variant_id')::uuid is null;
    if found then raise exception 'shape'; end if;
  exception when others then
    raise exception using errcode = 'P0001', message = 'place_order:invalid_lines';
  end;

  -- Resolve the lines ONCE. Every read below uses this one snapshot, so the
  -- order total, the part totals and the item lines cannot disagree even if a
  -- price changes while the function runs.
  select coalesce(jsonb_agg(to_jsonb(r) order by r.first_pos), '[]'::jsonb)
    into v_lines from place_order_lines(p_lines) r;
  -- the same variant sent twice is merged, so check the merged quantity too
  if exists (select 1 from jsonb_to_recordset(v_lines) as q(qty int) where q.qty > 100) then
    raise exception using errcode = 'P0001', message = 'place_order:invalid_lines';
  end if;
  -- a note is free text; 500 characters is a technical guard, not a business limit
  if exists (select 1 from jsonb_to_recordset(v_lines) as n(note text) where length(n.note) > 500) then
    raise exception using errcode = 'P0001', message = 'place_order:note_too_long';
  end if;

  for v_r in select * from jsonb_to_recordset(v_lines) as l(variant_id uuid, qty int, note text, first_pos int, item_id uuid,
        item_name jsonb, variant_label jsonb, unit_price bigint, vendor_id uuid,
        delivery_mode text, commission_pct_override numeric, found boolean,
        available boolean, vendor_active boolean, by_weight boolean) order by first_pos loop
    if not v_r.found then
      raise exception using errcode = 'P0001', message = 'place_order:item_not_found';
    end if;
    if v_r.by_weight then
      raise exception using errcode = 'P0001', message = 'place_order:weight_item_not_supported';
    end if;
    if not v_r.vendor_active then
      raise exception using errcode = 'P0001', message = 'place_order:vendor_unavailable';
    end if;
    if not vendor_is_open(v_r.vendor_id) then
      raise exception using errcode = 'P0001', message = 'place_order:vendor_closed';
    end if;
    if not v_r.available then
      raise exception using errcode = 'P0001', message = 'place_order:item_unavailable';
    end if;
    if not (v_r.vendor_id = any (v_vendors)) then
      v_vendors := v_vendors || v_r.vendor_id;
    end if;
  end loop;

  -- Q48/Q49, per part from the same snapshot the prices came from. A missing
  -- item row counts as needing preparation: the safe side is that it waits.
  select coalesce(array_agg(distinct l.vendor_id), '{}'::uuid[])
    into v_prep_vendors
    from jsonb_to_recordset(v_lines) as l(item_id uuid, vendor_id uuid)
    left join items i on i.id = l.item_id
   where coalesce(i.needs_preparation, true);

  v_n := coalesce(array_length(v_vendors, 1), 0);
  if v_n > 1 and (not coalesce(setting_bool('multi_vendor_cart_enabled'), false)
                  or v_n > coalesce(setting_num('max_vendors_per_cart'), 1)) then
    raise exception using errcode = 'P0001', message = 'place_order:too_many_vendors';
  end if;
  -- Q37: pickup is single-vendor in v1 unless the setting says otherwise
  if v_pickup and v_n > 1
     and not coalesce(setting_bool('pickup_multi_vendor_enabled'), false) then
    raise exception using errcode = 'P0001', message = 'place_order:pickup_one_vendor';
  end if;
  -- a cart mixing platform riders and an own-rider vendor is blocked
  if (select count(distinct delivery_mode) from jsonb_to_recordset(v_lines) as l(variant_id uuid, qty int, note text, first_pos int, item_id uuid,
        item_name jsonb, variant_label jsonb, unit_price bigint, vendor_id uuid,
        delivery_mode text, commission_pct_override numeric, found boolean,
        available boolean, vendor_active boolean, by_weight boolean)) > 1 then
    raise exception using errcode = 'P0001', message = 'place_order:mixed_delivery_modes';
  end if;

  -- delivery fee legs, one per vendor in cart order. Distances are needed only
  -- when a setting makes them matter (per-distance mode or a delivery range);
  -- the flat fee never reads them.
  v_need_distance := not v_pickup and (
                     coalesce(setting_text('delivery_fee_mode'), 'flat') = 'per_distance'
                     or setting_num('delivery_range_km') is not null);
  foreach v_vendor in array v_vendors loop
    -- Known limitation: the vendor's oldest active branch, not the nearest.
    -- Fine while every vendor has one branch; revisit when branches multiply.
    select * into v_branch from vendor_branches
     where vendor_id = v_vendor and is_active order by created_at, id limit 1;
    if not found then
      raise exception using errcode = 'P0001', message = 'place_order:vendor_unavailable';
    end if;
    v_dist := 0;
    v_gap := null;
    if v_need_distance then
      if v_addr.location is null then
        raise exception using errcode = 'P0001', message = 'place_order:address_no_location';
      end if;
      if v_branch.location is null then
        raise exception using errcode = 'P0001', message = 'place_order:vendor_unavailable';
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
    -- nothing is delivered, so there is no fee and no distance is read
    -- no fee formula applies to a pickup order
    v_fee := jsonb_build_object('fee_piasters', 0, 'formula', null,
                                'out_of_range', false, 'mode', 'flat');
  else
    v_fee := calc_delivery_fee(v_legs);
  end if;

  select sum(unit_price * qty) into v_items_total from jsonb_to_recordset(v_lines) as l(variant_id uuid, qty int, note text, first_pos int, item_id uuid,
        item_name jsonb, variant_label jsonb, unit_price bigint, vendor_id uuid,
        delivery_mode text, commission_pct_override numeric, found boolean,
        available boolean, vendor_active boolean, by_weight boolean);

  insert into orders (
    id, customer_id, address_id, address_line, address_phone, address_location,
    items_total, delivery_fee_total, total_payable, fee_formula,
    extra_vendor_pct, out_of_range, settings_snapshot, derived_status,
    needs_confirmation_call)
  values (
    coalesce(v_order, gen_random_uuid()),
    v_uid,
    case when v_pickup then null else v_addr.id end,
    case when v_pickup then null else v_addr.line end,
    case when v_pickup then null else v_addr.phone end,
    case when v_pickup then null else v_addr.location end,
    v_items_total, (v_fee ->> 'fee_piasters')::bigint,
    v_items_total + (v_fee ->> 'fee_piasters')::bigint,
    v_fee ->> 'formula', setting_num('extra_vendor_fee_pct'),
    (v_fee ->> 'out_of_range')::boolean,
    jsonb_build_object(
      'cancel_window_min', v_cancel_min,
      'commission_pct', setting_num('commission_pct'),
      'delivery_fee_mode', v_fee ->> 'mode',
      'delivery_range_km', setting_num('delivery_range_km')),
    'placed',
    -- Q27: a flagged customer's order waits for a confirmation call
    v_user.is_flagged)
  returning id into v_order;

  foreach v_vendor in array v_vendors loop
    v_i := v_i + 1;
    select * into v_branch from vendor_branches
     where vendor_id = v_vendor and is_active order by created_at, id limit 1;
    select delivery_mode into v_mode from vendors where id = v_vendor;
    -- audit only: this part's position fee (the fee is charged once, on the order)
    if v_pickup then
      -- nothing is delivered, so no part carries a fee step
      v_step_fee := 0;
    else
      v_step_fee := (calc_delivery_fee(
          (select coalesce(jsonb_agg(x), '[]'::jsonb)
             from jsonb_array_elements(v_legs) with ordinality t(x, n) where n <= v_i))
        ->> 'fee_piasters')::bigint - v_prev_fee;
      v_prev_fee := v_prev_fee + v_step_fee;
    end if;
    insert into order_parts (
      order_id, vendor_id, branch_id, fulfilment, delivery_mode, flow_code,
      status_code, items_total, delivery_fee_step, commission_pct,
      prep_time_min, release_at, cancellable_until, needs_preparation)
    select v_order, v_vendor, v_branch.id, p_fulfilment,
           case when v_pickup then null else v_mode end,
           case when v_pickup then 'pickup'
                when v_mode = 'own_riders' then 'delivery_own_rider'
                else 'delivery_platform' end,
           'placed', sum(l.unit_price * l.qty), v_step_fee,
           case when v_pickup or v_mode = 'own_riders' then null
             else coalesce(max(l.commission_pct_override), setting_num('commission_pct')) end,
           -- release_at = now() is right for ASAP orders only; scheduled orders
           -- (not built) will release later
           v_branch.prep_time_min, now(),
           now() + make_interval(mins => v_cancel_min::int),
           (v_vendor = any (v_prep_vendors))
      from jsonb_to_recordset(v_lines) as l(variant_id uuid, qty int, note text, first_pos int, item_id uuid,
        item_name jsonb, variant_label jsonb, unit_price bigint, vendor_id uuid,
        delivery_mode text, commission_pct_override numeric, found boolean,
        available boolean, vendor_active boolean, by_weight boolean) where l.vendor_id = v_vendor
    returning id into v_part;

    insert into order_items (
      part_id, item_id, item_name, variant_label, note, quantity, unit_price, line_total)
    select v_part, l.item_id, l.item_name, l.variant_label, l.note, l.qty,
           l.unit_price, l.unit_price * l.qty
      from jsonb_to_recordset(v_lines) as l(variant_id uuid, qty int, note text, first_pos int, item_id uuid,
        item_name jsonb, variant_label jsonb, unit_price bigint, vendor_id uuid,
        delivery_mode text, commission_pct_override numeric, found boolean,
        available boolean, vendor_active boolean, by_weight boolean)
     where l.vendor_id = v_vendor order by l.first_pos;

    -- every status change is an append-only event; the trigger derives the
    -- order status from the parts
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role, meta)
    values (v_order, v_part, 'placed', v_uid, 'system',
            jsonb_build_object('source', 'place_order'));

    -- Q14: nothing to prepare, so the system accepts at placement and dispatch
    -- can start now. A held order (Q27) waits for the admin: is_held is set here.
    if not (v_vendor = any (v_prep_vendors))
       and not (select p.is_held from order_parts p where p.id = v_part) then
      insert into order_events (order_id, part_id, status_code, actor_id, actor_role, meta)
      values (v_order, v_part, 'accepted', null, 'system',
              jsonb_build_object('source', 'place_order', 'auto_accepted', true,
                                 'reason', 'no_preparation_item'));
    end if;
  end loop;

  if p_promo_code is not null and btrim(p_promo_code) <> '' then
    v_promo := apply_promo_to_order(v_order, btrim(p_promo_code));
    if not (v_promo ->> 'valid')::boolean then
      -- the whole order rolls back: a bad code never places an order silently
      raise exception using errcode = 'P0001',
        message = 'place_order:promo_' || coalesce(v_promo ->> 'error', 'invalid');
    end if;
  end if;

  if v_key is null then
    -- an old app build sends no key and keeps working; this row is how we see
    -- how often that still happens
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (v_uid, 'place_order_without_idempotency_key', 'orders', v_order::text,
            jsonb_build_object('source', 'place_order'));
  end if;

  return v_order;
end;
$function$;

revoke execute on function public.place_order(uuid, jsonb, text, text, text) from public, anon;
grant execute on function public.place_order(uuid, jsonb, text, text, text) to authenticated;
