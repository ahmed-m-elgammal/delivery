-- 0109: the open pool. Every online rider sees the orders waiting for a rider,
-- and takes one order: every bag in it.
--
-- Ali's decisions (6 Dec 2026): a rider sees every live order and can take any
-- of them (Telegram 5596899627, message 67114342; rules-v1 section 5 item 2),
-- and one order goes to one rider. A cart with two vendors is two parts; the
-- rider who takes the order carries both bags and earns the one delivery fee,
-- because record_delivery_ledger (0060) writes the fee once per order. So the
-- pool lists ORDERS and the claim takes an ORDER: all its waiting parts or none.
-- Nothing here touches money, a ledger row, order_events or a status.
--
-- rider_pool(): the orders with a bag waiting for a rider, nearest first. Waiting
--   is part_waiting_for_rider (0102), so the pool cannot disagree with the board.
--   An order with any bag already held by a rider is not in it. A pool card has
--   no customer name, phone or address (0084: only rider_card_json carries
--   those, and only for a part already assigned). Distance is
--   rider_locations to vendor_branches; no location row means a null distance,
--   sorted last. An offline rider gets online=false and an empty list.
--   It also carries active_claims and max_active_claims so the screen can say
--   "finish your current delivery first" before a tap.
--
-- rider_claim(order): one conditional UPDATE over every waiting part of the
--   order, whose predicate is part_waiting_for_rider. The loser blocks on the row
--   lock, re-checks the predicate, matches nothing, and gets already_taken. If the
--   updated count differs from the expected count the claim is refused and the
--   exception rolls everything back. Locks: the order row, then the part rows,
--   the order every other writer uses. The cap (setting rider_max_active_claims,
--   default 1, counted in ORDERS) is checked in the same transaction under a
--   per-rider advisory lock taken before any row lock. It leaves the same
--   accepted dispatch_offers row per bag that admin_assign_rider (0053) leaves.
--   admin_assign_rider is untouched; it can still split an order across riders,
--   which is out of scope here by decision.
--
-- Codes, P0001, the rider_order: family (0084): not_signed_in, not_a_rider,
--   not_online, vendor_rider, too_many_active, already_taken. An unknown id
--   answers already_taken so ids cannot be probed.
--
-- order_parts_rider_pool: a select policy so a rider can read a waiting part.
--   Additive to 0025's order_parts_read; select only.

drop function if exists rider_pool_card_json(uuid);
drop function if exists rider_pool();
drop function if exists rider_claim(uuid);
drop function if exists rider_active_claim_count(uuid);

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
                                  p.rider_id, p.is_held)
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
                                        p.rider_id, p.is_held)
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
                                  p.rider_id, p.is_held)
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
                                p.rider_id, p.is_held);

  -- the claim: every waiting bag in one statement. A bag taken a microsecond
  -- ago matches nothing, so the count comes up short and the claim is refused.
  with taken as (
    update order_parts p
       set rider_id = v_uid
     where p.order_id = p_order_id
       and part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                  p.rider_id, p.is_held)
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
  part_waiting_for_rider(fulfilment, delivery_mode, status_code, rider_id, is_held)
  and (select has_role('rider'))
);

-- the cap is a setting: raise it from the dashboard, no migration
insert into settings (key, value, description) values
  ('rider_max_active_claims', '1'::jsonb,
   'Open orders one rider may hold at once (default 1: each is cash in hand)')
on conflict (key) do nothing;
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
