-- NOTE (26 Dec 2026): this file is frozen exactly as marketak-test recorded it,
-- and it carries a bug: the orders insert below lists scheduled_for in its
-- columns and not in its values, so place_order raises for every caller. It is
-- not fixed here because the ledger never re-applies a recorded file and a
-- changed file blocks the whole apply (drift). 0347 carries the corrected
-- function and repairs the project; a fresh project applies this file and then
-- 0347 in the same run, so the broken version never serves.
-- 0345: a real release time, and a floor under it.
--
-- Ali's decision, 26 Dec 2026: a home kitchen takes orders for later today, at
-- least 30 minutes ahead. The skeleton has been in the schema since 0006 and
-- nothing wrote it: orders.scheduled_for and order_parts.release_at exist, the
-- four settings are seeded, and place_order wrote now() with a comment saying
-- scheduled orders were not built (0232:295).
--
-- This is 5a and only 5a: the chosen time and the floor. No slot grid, no cap.
--
--   * place_order gains p_scheduled_for. Null is an ordinary ASAP order and
--     every existing caller keeps its behaviour, including an older build.
--   * the floor is scheduled_min_lead_min, and the seed becomes 30 (his number);
--     a slot closer than that is refused place_order:slot_too_soon, and more
--     than a week out is refused place_order:slot_too_far.
--   * the "is she open" guard now asks about the slot, not about now: a mom who
--     is closed at 10am and cooking at 7pm must not be refused at checkout.
--   * order_parts.release_at becomes the slot minus scheduled_vendor_release_min,
--     which is the clock the vendor alert (0056) and the accept deadline (0050)
--     already count from, so those land correctly with no further change.
--
-- The old six-argument form is dropped rather than overloaded: two would make a
-- six-argument call ambiguous and the old one would win as the exact match.

drop function if exists public.place_order(uuid, jsonb, text, text, text, text);

CREATE OR REPLACE FUNCTION public.place_order(p_address_id uuid, p_lines jsonb, p_promo_code text DEFAULT NULL::text, p_fulfilment text DEFAULT 'delivery'::text, p_idempotency_key text DEFAULT NULL::text, p_note text DEFAULT NULL::text, p_scheduled_for timestamptz DEFAULT NULL::text::timestamptz)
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
  v_slot timestamptz;
  v_i int := 0;
  v_cancel_min numeric := coalesce(setting_num('cancel_window_min'), 5);
  v_promo jsonb;
  v_lines jsonb;
  v_pickup boolean;
  v_key text;
  v_prep_vendors uuid[];
  v_note text;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'place_order:not_signed_in';
  end if;
  -- the request is free text with a technical cap, checked before the retry
  -- lookup below and so before the first write: a long note must not leave an
  -- order_requests row pointing at an order that was never written. The cost is
  -- that a retry carrying an over-long note is refused rather than answered.
  v_note := nullif(btrim(coalesce(p_note, '')), '');
  if v_note is not null and length(v_note) > 500 then
    raise exception using errcode = 'P0001', message = 'place_order:note_too_long';
  end if;
  -- A retried checkout lands on the order it already placed, before every
  -- other validation and before any write: a retry answers even if the address,
  -- the profile or the menu changed since, and the loser of a simultaneous pair
  -- must not redeem a promo or write a ledger row on its way out. The insert IS
  -- the decision, not a read-then-write: the primary key lets exactly one of two
  -- simultaneous calls insert, and the other blocks on the index until the
  -- winner commits, then returns its order. Only the note check runs ahead.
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

  for v_r in select * from jsonb_populate_recordset(null::order_line_row, v_lines) as l order by first_pos loop
    if not v_r.found then
      raise exception using errcode = 'P0001', message = 'place_order:item_not_found';
    end if;
    -- the customer's own choices are judged before anything else about the
    -- item: a selection this item does not sell is a different refusal from a
    -- dish that ran out (0163 option_selection)
    if v_r.options_error is not null then
      raise exception using errcode = 'P0001',
        message = 'place_order:' || case when v_r.options_error = 'option_unavailable'
                                          then 'option_unavailable' else 'options_invalid' end;
    end if;
    if v_r.by_weight then
      raise exception using errcode = 'P0001', message = 'place_order:weight_item_not_supported';
    end if;
    if p_scheduled_for is not null then
    -- a slot has to be a real one: at least the floor ahead, and inside the
    -- hours of every shop in the bag at that time, not at the moment of placing
    if p_scheduled_for < now() + make_interval(mins => coalesce(setting_num('scheduled_min_lead_min'), 30)::int) then
      raise exception using errcode = 'P0001', message = 'place_order:slot_too_soon';
    end if;
    if p_scheduled_for > now() + interval '7 days' then
      raise exception using errcode = 'P0001', message = 'place_order:slot_too_far';
    end if;
    v_slot := p_scheduled_for;
  end if;
  if not v_r.vendor_active then
      raise exception using errcode = 'P0001', message = 'place_order:vendor_unavailable';
    end if;
    if not vendor_is_open(v_r.vendor_id, coalesce(v_slot, now())) then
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
    from jsonb_populate_recordset(null::order_line_row, v_lines) as l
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
  if (select count(distinct delivery_mode) from jsonb_populate_recordset(null::order_line_row, v_lines) as l) > 1 then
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

  select sum(unit_price * qty) into v_items_total from jsonb_populate_recordset(null::order_line_row, v_lines) as l;

  insert into orders (
    id, customer_id, address_id, address_line, address_phone, address_location,
    items_total, delivery_fee_total, total_payable, fee_formula,
    extra_vendor_pct, out_of_range, settings_snapshot, derived_status,
    needs_confirmation_call, note, scheduled_for)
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
    v_user.is_flagged,
    v_note)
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
           -- a scheduled order releases before its slot, and the vendor alert and
           -- accept deadline count from this (0050, 0056); an ASAP order releases now
           v_branch.prep_time_min,
           case when v_slot is null then now()
                else v_slot - make_interval(mins => coalesce(setting_num('scheduled_vendor_release_min'), 60)::int)
           end,
           now() + make_interval(mins => v_cancel_min::int),
           (v_vendor = any (v_prep_vendors))
      from jsonb_populate_recordset(null::order_line_row, v_lines) as l where l.vendor_id = v_vendor
    returning id into v_part;

    insert into order_items (
      part_id, item_id, item_name, variant_label, note, quantity, unit_price, line_total,
      options)
    select v_part, l.item_id, l.item_name, l.variant_label, l.note, l.qty,
           l.unit_price, l.unit_price * l.qty, l.options
      from jsonb_populate_recordset(null::order_line_row, v_lines) as l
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


revoke execute on function public.place_order(uuid, jsonb, text, text, text, text, timestamptz) from public;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'grant execute on function public.place_order(uuid, jsonb, text, text, text, text, timestamptz) to authenticated';
  end if;
end $g$;

-- the seed was 60; his number is 30. Only the untouched seed is moved, so a
-- value an admin has already set stays.
update settings
   set value = '30'::jsonb
 where key = 'scheduled_min_lead_min'
   and value = '60'::jsonb;
