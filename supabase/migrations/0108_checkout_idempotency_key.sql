-- 0108: a retried checkout lands on the order it already placed.
--
-- The customer taps place order, the request lands, the reply is lost, the app
-- retries, and today that makes a second order and a second charge. Measured
-- before this migration: two calls, same customer, same lines, two orders of
-- 12500 each.
--
-- The client sends one key per checkout attempt and reuses it for every retry
-- of that attempt. order_requests is keyed by (customer_id, idempotency_key)
-- and carries the order id from the first statement: same customer and key
-- returns that order and does nothing else, a guessed key from another
-- customer gets its own row and its own order, and a different key is a new
-- order because ordering twice is normal.
--
-- The claim insert and the order creation commit together, on purpose. Two
-- steps would burn the key on a checkout that then failed and hand the retry
-- an order id that does not exist, so do not split them.
--
-- A call with no key behaves exactly as before, old app builds keep working,
-- and writes one audit_log row, place_order_without_idempotency_key, so we can
-- see which clients still send no key.

create table if not exists public.order_requests (
  customer_id uuid not null references public.users(id) on delete cascade,
  idempotency_key text not null,
  -- deferred: the claim is written before the order row in the same
  -- transaction, and the check belongs at commit
  order_id uuid not null references public.orders(id) on delete cascade
    deferrable initially deferred,
  created_at timestamptz not null default now(),
  primary key (customer_id, idempotency_key)
);

comment on table public.order_requests is
  'One row per checkout attempt: (customer, idempotency key) -> the order it created. Written only by place_order, in the same transaction as the order.';

alter table public.order_requests enable row level security;
-- no policies: only place_order (security definer) reads or writes it, and the
-- key is the customer's, so nothing else should see the row
grant select, insert, update, delete on public.order_requests to authenticated;

drop function if exists public.place_order(uuid, jsonb, text, text);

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
    -- RED PROOF ONLY: a retry overwrites the claim instead of being handed the
    -- order it already placed, so it falls through and places a second one
    on conflict (customer_id, idempotency_key) do update set order_id = excluded.order_id;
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
      prep_time_min, release_at, cancellable_until)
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
           now() + make_interval(mins => v_cancel_min::int)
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
