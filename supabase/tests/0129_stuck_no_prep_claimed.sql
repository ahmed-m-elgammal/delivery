-- 0129: a no-prep part a rider is carrying is a rider wait, not the vendor's.
--
-- 0124 and 0127 made an accepted part with nothing to prepare a rider wait, but
-- only while part_waiting_for_rider answered true, which it stops doing at the
-- claim. A claimed no-prep part therefore wore the vendor's prep allowance and
-- told admin the vendor was running late. Self-contained: every user, vendor and
-- order is created here on ids no other file uses (fd97), and it rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fd970000-0000-4000-8000-000000000001'),
  ('fd970000-0000-4000-8000-000000000002'),
  ('fd970000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name) values
  ('fd970000-0000-4000-8000-000000000001', 'google', true, 'Admin 097'),
  ('fd970000-0000-4000-8000-000000000002', 'google', true, 'Customer 097'),
  ('fd970000-0000-4000-8000-000000000003', 'google', true, 'Rider 097');
insert into user_roles (user_id, role, status) values
  ('fd970000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fd970000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fd970000-0000-4000-8000-000000000003', true, null);
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fd97b000-0000-4000-8000-00000000000a', 'market', 'st97-a', '{"en": "A"}', 'active', 'platform_riders');
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fd973000-0000-4000-8000-000000000001', 'fd970000-0000-4000-8000-000000000002', 5000, 2500, 7500),
  ('fd973000-0000-4000-8000-000000000002', 'fd970000-0000-4000-8000-000000000002', 1000, 0, 1000),
  ('fd973000-0000-4000-8000-000000000003', 'fd970000-0000-4000-8000-000000000002', 1000, 0, 1000);

-- six parts, each 30 minutes into its current step:
--   claimed   a no-prep bag a rider is already carrying
--   unclaimed a no-prep bag nobody has taken
--   cooking   a bag the kitchen is making, the case the vendor branch is for
--   pickup    a no-prep part the customer collects at the counter
--   ownrider  a no-prep part the vendor's own rider carries
--   accepted  a no-prep part the vendor accepted on a released held order
-- The last two are the shape a fulfilment-blind predicate gets wrong: no platform
-- rider is in play for either, so neither may be pointed at dispatch.
insert into order_parts (id, order_id, vendor_id, delivery_mode, flow_code, items_total,
                         commission_pct, prep_time_min, needs_preparation) values
  ('fd974000-0000-4000-8000-000000000001', 'fd973000-0000-4000-8000-000000000001',
   'fd97b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 1000, 20, 20, false),
  ('fd974000-0000-4000-8000-000000000002', 'fd973000-0000-4000-8000-000000000001',
   'fd97b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 1000, 20, 20, false),
  ('fd974000-0000-4000-8000-000000000003', 'fd973000-0000-4000-8000-000000000001',
   'fd97b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 1000, 20, 20, true);

insert into order_parts (id, order_id, vendor_id, fulfilment, delivery_mode, flow_code,
                         items_total, commission_pct, prep_time_min, needs_preparation) values
  ('fd974000-0000-4000-8000-000000000004', 'fd973000-0000-4000-8000-000000000002',
   'fd97b000-0000-4000-8000-00000000000a', 'pickup', null, 'pickup', 1000, 20, 20, false),
  ('fd974000-0000-4000-8000-000000000005', 'fd973000-0000-4000-8000-000000000003',
   'fd97b000-0000-4000-8000-00000000000a', 'delivery', 'own_riders', 'delivery_own_rider', 1000, 20, 20, false),
  ('fd974000-0000-4000-8000-000000000006', 'fd973000-0000-4000-8000-000000000001',
   'fd97b000-0000-4000-8000-00000000000a', 'delivery', 'platform_riders', 'delivery_platform', 1000, 20, 20, false);

update order_parts set status_code = 'accepted', accepted_at = now() - interval '30 minutes'
 where id in ('fd974000-0000-4000-8000-000000000001', 'fd974000-0000-4000-8000-000000000002',
              'fd974000-0000-4000-8000-000000000004', 'fd974000-0000-4000-8000-000000000005');
update order_parts set status_code = 'preparing', accepted_at = now() - interval '30 minutes'
 where id in ('fd974000-0000-4000-8000-000000000003', 'fd974000-0000-4000-8000-000000000006');
-- the rider holds the first bag
update order_parts set rider_id = 'fd970000-0000-4000-8000-000000000003'
 where id = 'fd974000-0000-4000-8000-000000000001';

-- every part carries the event that set its current step: admin_stuck_orders
-- measures from max(order_events.at) for that status and falls back to
-- created_at, which is now(), so a part with no event is never late
insert into order_events (order_id, part_id, status_code, actor_id, actor_role, at) values
  ('fd973000-0000-4000-8000-000000000001', 'fd974000-0000-4000-8000-000000000001',
   'accepted', null, 'system', now() - interval '30 minutes'),
  ('fd973000-0000-4000-8000-000000000001', 'fd974000-0000-4000-8000-000000000002',
   'accepted', null, 'system', now() - interval '30 minutes'),
  ('fd973000-0000-4000-8000-000000000001', 'fd974000-0000-4000-8000-000000000003',
   'accepted', 'fd970000-0000-4000-8000-000000000003', 'vendor_staff', now() - interval '31 minutes'),
  ('fd973000-0000-4000-8000-000000000001', 'fd974000-0000-4000-8000-000000000003',
   'preparing', 'fd970000-0000-4000-8000-000000000003', 'vendor_staff', now() - interval '30 minutes'),
  ('fd973000-0000-4000-8000-000000000002', 'fd974000-0000-4000-8000-000000000004',
   'accepted', 'fd970000-0000-4000-8000-000000000003', 'vendor_staff', now() - interval '30 minutes'),
  ('fd973000-0000-4000-8000-000000000003', 'fd974000-0000-4000-8000-000000000005',
   'accepted', 'fd970000-0000-4000-8000-000000000003', 'vendor_staff', now() - interval '30 minutes'),
  ('fd973000-0000-4000-8000-000000000001', 'fd974000-0000-4000-8000-000000000006',
   'preparing', 'fd970000-0000-4000-8000-000000000003', 'vendor_staff', now() - interval '30 minutes');

select set_config('request.jwt.claims', '{"sub":"fd970000-0000-4000-8000-000000000001"}', false);

-- the claimed bag: a rider wait, on the assigned clock
select t_assert((select r ->> 'waiting_on'
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fd974000-0000-4000-8000-000000000001') = 'rider',
  'a no-prep bag a rider is carrying waits on the rider, not the vendor');
select t_assert((select round((r ->> 'stuck_over_min')::numeric)
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fd974000-0000-4000-8000-000000000001')
                = 30 - coalesce(setting_num('stuck_assigned_min'), 20),
  'and it is timed with the assigned limit, as a claimed ready part is');

-- the unclaimed bag: the same bucket, the ready limit, exactly as 0127 left it
select t_assert((select r ->> 'waiting_on'
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fd974000-0000-4000-8000-000000000002') = 'rider',
  'an unclaimed no-prep bag still waits on the rider');
select t_assert((select round((r ->> 'stuck_over_min')::numeric)
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fd974000-0000-4000-8000-000000000002')
                = 30 - coalesce(setting_num('stuck_ready_min'), 15),
  'and keeps the ready limit 0127 gave it');

-- the cooking bag: the vendor branch is untouched, allowance and all
select t_assert((select r ->> 'waiting_on'
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fd974000-0000-4000-8000-000000000003') = 'vendor',
  'a bag that needs preparation is still the vendor''s');
select t_assert((select round((r ->> 'stuck_over_min')::numeric)
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fd974000-0000-4000-8000-000000000003')
                = 30 - (coalesce((select prep_time_min from order_parts
                                   where id = 'fd974000-0000-4000-8000-000000000003'), 15)
                        + coalesce(setting_num('late_prep_grace_min'), 5)),
  'and still wears prep_time plus grace');

-- a part at preparing that holds nothing to prepare: the vendor's, because the
-- vendor still has to tap ready and no rider is offered it
select t_assert((select r ->> 'waiting_on'
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fd974000-0000-4000-8000-000000000006') = 'vendor',
  'a no-prep part at preparing waits on the vendor, not on dispatch');
select t_assert((select round((r ->> 'stuck_over_min')::numeric)
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fd974000-0000-4000-8000-000000000006')
                = 30 - (coalesce((select prep_time_min from order_parts
                                   where id = 'fd974000-0000-4000-8000-000000000006'), 15)
                        + coalesce(setting_num('late_prep_grace_min'), 5)),
  'and keeps the vendor clock');

-- the two shapes with no platform rider in play: the vendor's, on the vendor
-- clock, as they were before this file existed
select t_assert((select r ->> 'waiting_on'
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fd974000-0000-4000-8000-000000000004') = 'vendor',
  'a no-prep pickup part is the vendor''s, not dispatch''s: the customer walks in');
select t_assert((select round((r ->> 'stuck_over_min')::numeric)
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fd974000-0000-4000-8000-000000000004')
                = 30 - (coalesce((select prep_time_min from order_parts
                                   where id = 'fd974000-0000-4000-8000-000000000004'), 15)
                        + coalesce(setting_num('late_prep_grace_min'), 5)),
  'and keeps the vendor clock');
select t_assert((select r ->> 'waiting_on'
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fd974000-0000-4000-8000-000000000005') = 'vendor',
  'a no-prep own-rider part is the vendor''s too: its own rider carries it');
select t_assert((select round((r ->> 'stuck_over_min')::numeric)
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fd974000-0000-4000-8000-000000000005')
                = 30 - (coalesce((select prep_time_min from order_parts
                                   where id = 'fd974000-0000-4000-8000-000000000005'), 15)
                        + coalesce(setting_num('late_prep_grace_min'), 5)),
  'and keeps the vendor clock as well');

-- ===== the shape itself, in one place =====
select t_assert(part_awaits_platform_rider('delivery', 'platform_riders', 'accepted', false),
  'a delivery part on our riders with nothing to prepare awaits one');
select t_assert(not part_awaits_platform_rider('delivery', 'platform_riders', 'accepted', true),
  'a part that needs preparation does not');
select t_assert(not part_awaits_platform_rider('delivery', 'platform_riders', 'accepted', null),
  'nor does one with no answer recorded, as 0121 had it');
select t_assert(not part_awaits_platform_rider('pickup', 'platform_riders', 'accepted', false),
  'a pickup does not: the customer collects it');
select t_assert(not part_awaits_platform_rider('delivery', 'own_riders', 'accepted', false),
  'nor does an own-rider part');
select t_assert(not part_awaits_platform_rider('delivery', 'platform_riders', 'ready', false),
  'and a ready part is not this shape: the pool question covers it');
select t_assert(not part_awaits_platform_rider('delivery', 'platform_riders', 'preparing', false),
  'nor is a part at preparing: the pool offers accepted parts only, and the vendor still taps ready');

-- part_waiting_for_rider restated through the helper answers exactly what 0121
-- defined, over every combination of its arguments
select t_assert(not exists (
  select 1
    from unnest(array['delivery', 'pickup']) f
   cross join unnest(array['platform_riders', 'own_riders', null]) dm
   cross join unnest(array['ready', 'accepted', 'preparing', 'placed', 'picked_up']) st
   cross join unnest(array[true, false, null]) np
   cross join unnest(array[null::uuid, 'fd970000-0000-4000-8000-000000000003'::uuid]) rid
   cross join unnest(array[false, true]) held
   where part_waiting_for_rider(f, dm, st, rid, held, np)
         is distinct from (f = 'delivery' and dm = 'platform_riders'
                           and (st = 'ready' or (st = 'accepted' and not coalesce(np, true)))
                           and rid is null and not held)),
  'part_waiting_for_rider still answers exactly as 0121 defined it, over every shape');

-- the clock is the event that set the step, so handing the bag to a rider does
-- not restart it: the wait is still counted from the acceptance
select t_assert((select round((r ->> 'stuck_over_min')::numeric)
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fd974000-0000-4000-8000-000000000001')
                = 30 - coalesce(setting_num('stuck_assigned_min'), 20),
  'the clock is the acceptance, not the claim');
rollback;
