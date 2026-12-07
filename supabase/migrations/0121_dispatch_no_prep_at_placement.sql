-- 0121: riders see a part with nothing to prepare at placement (Q14, Q48, Q49).
--
-- 0119 accepts such a part at placement, and 0102's pool only ever listed a
-- part in ready: "the one thing dispatch exists for" was a packed bag. A part
-- the system accepted has nothing to pack, so the rule's "at order placement
-- for orders that need none" needs the pool to ask a wider question.
--
-- The question is still asked in one place. part_waiting_for_rider gains a
-- sixth argument, the part's own preparation answer, and answers yes for a
-- ready part as before and for an accepted part that needed no preparation.
-- A part that needs preparation is untouched: it still waits for ready, and a
-- part with both kinds of product (Q49) is one of those.
--
-- Everything that decides or shows a claim reads that one definition, so all
-- of it is restated here with the sixth argument: rider_pool_card_json,
-- rider_pool, rider_claim (the read, the expected count and the update) and the
-- order_parts_rider_pool policy. Nothing else about them changes.

-- The one definition of "waiting for a rider", now knowing what the part holds.
-- A part the system accepted at placement because nothing in it needs
-- preparation (0119) is dispatchable the moment the order exists; everything
-- else still waits until the vendor marks it ready. The five-argument form from
-- 0102 stays, answering as it always did (a part that needs preparation), for
-- the readers that only ever ask about a ready part: admin_stuck_orders and the
-- tests that pin the old definition.
create or replace function part_waiting_for_rider(
  p_fulfilment text,
  p_delivery_mode text,
  p_status_code text,
  p_rider_id uuid,
  p_is_held boolean,
  p_needs_preparation boolean
) returns boolean
language sql immutable as $$
  select p_fulfilment = 'delivery'
     and p_delivery_mode = 'platform_riders'
     and (p_status_code = 'ready'
          or (p_status_code = 'accepted' and not coalesce(p_needs_preparation, true)))
     and p_rider_id is null
     and not coalesce(p_is_held, false)
$$;

comment on function part_waiting_for_rider(text, text, text, uuid, boolean, boolean) is
  'A delivery part on platform riders with nobody assigned that a rider may take now: ready, or accepted at placement because nothing in it needs preparation (0119). One definition, read by the pool, the claim and the policy.';

revoke execute on function part_waiting_for_rider(text, text, text, uuid, boolean, boolean) from public, anon;

-- One claimable order as the pool draws it, with no customer fields. The
-- distance is the nearest branch; the cash is the waiting bags plus the
-- order's one delivery fee, which is not per bag.
create or replace function rider_pool_card_json(p_order_id uuid) returns jsonb
language sql stable security definer set search_path = public, pg_temp as $$
  with w as (
    select p.id, p.ready_at, p.items_total, p.vendor_discount, p.promo_discount,
           v.name as vendor_name, b.name as branch_name, b.address as branch_address,
           case when b.location is null or rl.location is null then null
                else st_distance(rl.location, b.location) end as distance_m
      from order_parts p
      join vendors v on v.id = p.vendor_id
      left join vendor_branches b on b.id = p.branch_id
      left join rider_locations rl on rl.rider_id = (select auth.uid())
     where p.order_id = p_order_id
       and part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                  p.rider_id, p.is_held, p.needs_preparation)
  )
  select jsonb_build_object(
    'order_id', o.id,
    'number', order_code(o.id),
    'ready_at', (select max(w.ready_at) from w),
    'part_count', (select count(*) from w),
    'item_count', coalesce((select sum(i.quantity) from order_items i
                             join w on w.id = i.part_id
                            where i.cancelled_at is null), 0),
    -- The cash the rider takes at the door: every waiting bag, plus the order's
    -- one delivery fee unless a part was already delivered and the ledger has
    -- written it (0024). One order goes to one rider, so no other part can carry
    -- it first. This is the same guard rider_card_json (0101) uses, so the pool
    -- figure and the figure after the claim agree.
    'cash_piasters', coalesce((select sum(w.items_total - coalesce(w.vendor_discount, 0)
                                           - coalesce(w.promo_discount, 0)) from w), 0)
      + case when order_fee_ledgered(o.id) then 0
             else o.delivery_fee_total - coalesce(o.delivery_discount, 0) end,
    'delivery_fee_piasters', o.delivery_fee_total - coalesce(o.delivery_discount, 0),
    'delivery_fee_collected', order_fee_ledgered(o.id),
    'distance_m', (select round(min(w.distance_m))::bigint from w
                    where w.distance_m is not null),
    'vendors', coalesce((
      select jsonb_agg(jsonb_build_object(
               'vendor_name_ar', w.vendor_name ->> 'ar',
               'vendor_name_en', coalesce(w.vendor_name ->> 'en', w.vendor_name ->> 'ar'),
               'branch_name', w.branch_name,
               'branch_address', w.branch_address,
               'distance_m', case when w.distance_m is null then null
                                  else round(w.distance_m)::bigint end) order by w.id)
        from w), '[]'::jsonb),
    'server_time', now())
  from orders o
 where o.id = p_order_id
$$;

-- Orders, not parts: a rider carrying a two-vendor order holds one claim, or a
-- cap of one would refuse them their own second bag. Same set as
-- rider_has_active_part (0090).
create or replace function rider_active_claim_count(p_rider uuid) returns int
language sql stable security definer set search_path = public, pg_temp as $$
  select count(distinct p.order_id)::int
    from order_parts p
    join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
   where p.rider_id = p_rider and not ss.is_terminal
$$;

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
             and not exists (
               select 1 from order_parts q
                where q.order_id = p.order_id and q.rider_id is not null)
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
                        where q.order_id = p.order_id and q.rider_id is not null
                          and q.rider_id <> v_uid)) then
    raise exception 'rider_order:already_taken' using errcode = 'P0001';
  end if;
  if rider_active_claim_count(v_uid) >= v_cap then
    raise exception 'rider_order:too_many_active' using errcode = 'P0001';
  end if;

  -- lock order every writer here uses: the order row, then the parts
  perform 1 from orders where id = p_order_id for update;

  -- an order somebody else already carries a bag of is not claimable
  if exists (select 1 from order_parts q
              where q.order_id = p_order_id and q.rider_id is not null
                and q.rider_id <> v_uid) then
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

drop policy if exists order_parts_rider_pool on order_parts;
create policy order_parts_rider_pool on order_parts for select using (
  part_waiting_for_rider(fulfilment, delivery_mode, status_code, rider_id, is_held,
                         needs_preparation)
  and (select has_role('rider'))
);

insert into setting_rules (key, kind, min_value, max_value, options, nullable) values
  ('rider_max_active_claims', 'int', 1, 10, null, false)
on conflict (key) do nothing;

revoke execute on function rider_pool_card_json(uuid) from public, anon;
revoke execute on function rider_pool() from public, anon;
revoke execute on function rider_claim(uuid) from public, anon;
revoke execute on function rider_active_claim_count(uuid) from public, anon;
grant execute on function rider_pool() to authenticated;
grant execute on function rider_claim(uuid) to authenticated;
-- a policy predicate runs with the caller's privileges; 0102 granted this
-- function to nobody, so without this a rider selecting a part gets
-- "permission denied for function"
grant execute on function part_waiting_for_rider(text, text, text, uuid, boolean)
  to authenticated;
grant execute on function part_waiting_for_rider(text, text, text, uuid, boolean, boolean)
  to authenticated;
