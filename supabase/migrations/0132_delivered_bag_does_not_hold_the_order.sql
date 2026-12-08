-- 0132: a bag a rider already delivered does not hold the order against others.
--
-- 0121 excluded an order from every rider's pool, and refused every other
-- rider's claim, as soon as any bag of it had a rider - without asking whether
-- that rider had finished. A bag delivered is terminal, so the rider is not on
-- the order any more, and the bags still waiting in it had nobody who could take
-- them: the pool hid the order and a claim answered already_taken. 0130 stops a
-- bag joining a rider who has finished; this is the other side, so the bag left
-- behind really does reach a pool.
--
-- The filter is the one 0130 uses: the other bag must be open (not terminal in
-- its own flow). Both predicates are restated here, rider_pool's exclusion and
-- rider_claim's read and its locked check, and nothing else about them changes.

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
            left join vendor_branches b on b.id = p.branch_id
            left join rider_locations rl on rl.rider_id = v_uid
           where part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                        p.rider_id, p.is_held, p.needs_preparation)
             -- a bag somebody already delivered does not hold the order: its
             -- rider has finished and is not the rider on it any more, so the
             -- order must stay offerable to whoever can take the bags left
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

create or replace function rider_claim(p_order_id uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_cap int := greatest(1, coalesce(setting_num('rider_max_active_claims'), 1)::int);
  v_expected int;
  v_taken int;
  v_part uuid;
  v_parts uuid[];
begin
  if v_uid is null then
    raise exception 'rider_order:not_signed_in' using errcode = 'P0001';
  end if;
  if not has_role('rider') then
    raise exception 'rider_order:not_a_rider' using errcode = 'P0001';
  end if;
  if not exists (
    select 1 from riders r where r.user_id = v_uid and r.vendor_id is null and r.is_online) then
    if exists (select 1 from riders r where r.user_id = v_uid and r.vendor_id is not null) then
      raise exception 'rider_order:vendor_rider' using errcode = 'P0001';
    end if;
    raise exception 'rider_order:not_online' using errcode = 'P0001';
  end if;

  -- One claim at a time per rider, before any row lock, so the cap cannot be
  -- spent twice by two claims landing together. Nothing is held under it.
  perform pg_advisory_xact_lock(hashtextextended('rider_claim:' || v_uid::text, 0));

  -- A read, only so a taken order answers already_taken rather than
  -- too_many_active when the caller is also at the cap. It decides nothing:
  -- the UPDATE below is the decision.
  if not exists (
    select 1 from order_parts p
     where p.order_id = p_order_id
       and part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                  p.rider_id, p.is_held, p.needs_preparation)
       and not exists (select 1 from order_parts q
                        join status_steps qs on qs.flow_code = q.flow_code
                                            and qs.code = q.status_code
                        where q.order_id = p.order_id and q.rider_id is not null
                          and q.rider_id <> v_uid and not qs.is_terminal)) then
    raise exception 'rider_order:already_taken' using errcode = 'P0001';
  end if;
  if rider_active_claim_count(v_uid) >= v_cap then
    raise exception 'rider_order:too_many_active' using errcode = 'P0001';
  end if;

  -- lock order every writer here uses: the order row, then the parts
  perform 1 from orders where id = p_order_id for update;

  -- an order somebody else still carries an open bag of is not claimable; a bag
  -- they already delivered is not a claim on it (0132)
  if exists (select 1 from order_parts q
              join status_steps qs on qs.flow_code = q.flow_code and qs.code = q.status_code
              where q.order_id = p_order_id and q.rider_id is not null
                and q.rider_id <> v_uid and not qs.is_terminal) then
    raise exception 'rider_order:already_taken' using errcode = 'P0001';
  end if;

  -- the bags this claim must take; stable, the order row is locked
  select count(*) into v_expected from order_parts p
   where p.order_id = p_order_id
     and part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                p.rider_id, p.is_held, p.needs_preparation);

  -- the claim: every waiting bag in one statement. A bag taken a microsecond
  -- ago matches nothing, so the count comes up short and the claim is refused.
  with taken as (
    update order_parts p
       set rider_id = v_uid
     where p.order_id = p_order_id
       and part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                  p.rider_id, p.is_held, p.needs_preparation)
    returning p.id
  )
  select count(*), array_agg(t.id order by t.id) into v_taken, v_parts from taken t;
  if v_taken = 0 or v_taken <> v_expected then
    raise exception 'rider_order:already_taken' using errcode = 'P0001';
  end if;

  -- the same offer row per bag that admin_assign_rider leaves (0053)
  foreach v_part in array v_parts loop
    update dispatch_offers
       set rider_id = v_uid, offered_at = now(), answered_at = now()
     where part_id = v_part and answer = 'accepted';
    if not found then
      insert into dispatch_offers (part_id, rider_id, answer, answered_at)
      values (v_part, v_uid, 'accepted', now());
    end if;
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (v_uid, 'rider_claim', 'order_parts', v_part::text,
            jsonb_build_object('order_id', p_order_id));
  end loop;

  -- the parts changed, not the order row: touch it so Realtime tells every board
  update orders set updated_at = now() where id = p_order_id;

  return jsonb_build_object(
    'order_id', p_order_id,
    'parts', (select jsonb_agg(rider_card_json(x) order by x) from unnest(v_parts) x));
end;
$$;
