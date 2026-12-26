-- 0355: nothing is offered or readied before its hour.
--
-- A scheduled order is placed hours before it is cooked. Two paths ignored that
-- and treated it as an order for now:
--
--   * auto_confirm_part (0315) accepted, put it in preparation and marked it
--     ready at placement, for a shop with the flag on. That is food cooked at
--     11am for a 7pm slot, and a bag the rider pool could see all afternoon.
--     It now leaves a part alone until release_at, which is the slot minus
--     scheduled_vendor_release_min (0352): a scheduled order waits for the
--     shop's own tap, and the flag keeps doing its job for orders for now.
--   * rider_pool (0132) offered the order to every online rider from placement,
--     because it only asks whether a part is waiting for a rider. It now also
--     asks whether the order's hour is close: scheduled_dispatch_lead_min
--     before the slot (rules-v1 Q28), which is 30 minutes by default.
--
-- Moms were already safe on the first count (0342 forces the flag off for her,
-- and her food needs preparing), but the picker is offered on every cart, so
-- both paths were live for restaurants.

create or replace function auto_confirm_part() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_part order_parts%rowtype;
  v_meta jsonb := jsonb_build_object('source', 'auto_confirm');
begin
  select * into v_part from order_parts where id = new.id;
  -- the part is gone again (the placing transaction rolled it back or deleted
  -- it): nothing to move
  if not found then
    return null;
  end if;
  if v_part.fulfilment <> 'delivery' or v_part.is_held then
    return null;
  end if;
  if not exists (select 1 from vendors v where v.id = v_part.vendor_id and v.auto_confirm) then
    return null;
  end if;
  -- 0355: nothing is confirmed or marked ready before its hour. A scheduled order
  -- is placed hours before anyone cooks it, and this flag exists to move an order
  -- the shop cannot work, not to cook dinner at 11am for a 7pm slot.
  if v_part.release_at is not null and v_part.release_at > now() then
    return null;
  end if;

  -- A refusal here must never take the customer's order down with it. This runs
  -- at commit, so an exception raised now would abort the placement that has
  -- already been accepted and answered - and the one thing that can change under
  -- it is a row 0026 reads, status_steps.set_by_roles, which an admin can edit.
  -- A shop whose flag cannot be honoured is left waiting for the shop, the way it
  -- was before the flag, and the failure is on the trail.
  begin
    if v_part.status_code = 'placed' then
      perform order_part_advance(v_part.id, 'accept', null, null, 'system',
                                 v_meta || jsonb_build_object('auto_accepted', true));
      select * into v_part from order_parts where id = new.id;
    end if;
    if v_part.status_code in ('accepted', 'preparing') then
      perform order_part_advance(v_part.id, 'ready', null, null, 'system',
                                 v_meta || jsonb_build_object('auto_ready', true));
    end if;
  exception when others then
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (null, 'auto_confirm_failed', 'order_parts', new.id::text,
            jsonb_build_object('sqlstate', sqlstate, 'message', sqlerrm,
                               'order_id', v_part.order_id));
  end;
  return null;
end $$;

create or replace function rider_pool() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_online boolean;
  v_cap int := greatest(1, coalesce(setting_num('rider_max_active_claims'), 1)::int);
begin
  if v_uid is null then
    raise exception 'rider_order:not_signed_in' using errcode = 'P0001';
  end if;
  if not has_role('rider') then
    raise exception 'rider_order:not_a_rider' using errcode = 'P0001';
  end if;
  -- platform rider: riders.vendor_id null, as admin_assign_rider selects (0053)
  v_online := exists (
    select 1 from riders r where r.user_id = v_uid and r.vendor_id is null and r.is_online);
  -- a vendor's own rider is another side (rules-v1 section 5 item 6): say so
  -- rather than calling an online person offline
  if not v_online and exists (
    select 1 from riders r where r.user_id = v_uid and r.vendor_id is not null) then
    raise exception 'rider_order:vendor_rider' using errcode = 'P0001';
  end if;
  return jsonb_build_object(
    'online', v_online,
    'active_claims', rider_active_claim_count(v_uid),
    'max_active_claims', v_cap,
    'orders', case when not v_online then '[]'::jsonb else coalesce((
      select jsonb_agg(rider_pool_card_json(w.order_id)
                       order by w.distance_m nulls last, w.ready_at, w.order_id)
        from (
          select p.order_id,
                 max(p.ready_at) as ready_at,
                 min(case when b.location is null or rl.location is null then null
                          else st_distance(rl.location, b.location) end) as distance_m
            from order_parts p
            join orders o on o.id = p.order_id
            left join vendor_branches b on b.id = p.branch_id
            left join rider_locations rl on rl.rider_id = v_uid
           where part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                        p.rider_id, p.is_held, p.needs_preparation)
             -- a bag somebody already delivered does not hold the order: its
             -- rider has finished and is not the rider on it any more, so the
             -- order must stay offerable to whoever can take the bags left
             -- 0355: a scheduled order reaches a rider only when its hour is
             -- close - scheduled_dispatch_lead_min before the slot (rules-v1 Q28).
             -- Without this the pool offered a 7pm order at 11am, because the
             -- part was already 'ready' from placement.
             and (o.scheduled_for is null
                  or o.scheduled_for <= now() + make_interval(mins => coalesce(setting_num('scheduled_dispatch_lead_min'), 30)::int))
             and not exists (
               select 1 from order_parts q
                join status_steps qs on qs.flow_code = q.flow_code and qs.code = q.status_code
                where q.order_id = p.order_id and q.rider_id is not null
                  and not qs.is_terminal)
           group by p.order_id
        ) w), '[]'::jsonb) end,
    'server_time', now());
end;
$$;

revoke execute on function auto_confirm_part() from public;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function auto_confirm_part() from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function auto_confirm_part() from authenticated;
  end if;
end $g$;
