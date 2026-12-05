-- 0102: one definition of waiting for a rider, and the order carries it. The
-- case that matters is the mixed one: a two-part order with one part ready and
-- unassigned and one part still cooking derives to preparing, so the order's own
-- status cannot say that somebody is standing there with a bag. Rolls back. Ids
-- use the fe01 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe010000-0000-4000-8000-000000000001'),
  ('fe010000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, email) values
  ('fe010000-0000-4000-8000-000000000001', 'google', true, 'Admin 101', 'admin101@test.example'),
  ('fe010000-0000-4000-8000-000000000002', 'google', true, 'Customer 101', 'cust101@test.example');
insert into user_roles (user_id, role, status) values
  ('fe010000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fe011000-0000-4000-8000-00000000000a', 'restaurant', 'wr101-a', '{"ar": "أ", "en": "A"}', 'active'),
  ('fe011000-0000-4000-8000-00000000000b', 'restaurant', 'wr101-b', '{"ar": "ب", "en": "B"}', 'active');

-- one order, two vendors: part a ready with nobody assigned, part b still cooking
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fe013000-0000-4000-8000-000000000001', 'fe010000-0000-4000-8000-000000000002', 5000, 2500, 7500);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, commission_pct) values
  ('fe014000-0000-4000-8000-00000000000a', 'fe013000-0000-4000-8000-000000000001',
   'fe011000-0000-4000-8000-00000000000a', 'delivery_platform', 2500, 20),
  ('fe014000-0000-4000-8000-00000000000b', 'fe013000-0000-4000-8000-000000000001',
   'fe011000-0000-4000-8000-00000000000b', 'delivery_platform', 2500, 20);
update order_parts set status_code = 'ready' where id = 'fe014000-0000-4000-8000-00000000000a';
update order_parts set status_code = 'preparing' where id = 'fe014000-0000-4000-8000-00000000000b';

select set_config('request.jwt.claims', '{"sub":"fe010000-0000-4000-8000-000000000001"}', false);

-- the order is not ready, and the ready part is still the thing to act on
select t_assert(derive_order_status('fe013000-0000-4000-8000-000000000001') = 'preparing',
  'a ready part beside a cooking part leaves the order preparing');
select t_assert((admin_order_json('fe013000-0000-4000-8000-000000000001') ->> 'waitingForRider')::boolean,
  'the order still says a part is waiting for a rider');

-- a rider takes it: nothing is waiting any more
update order_parts set rider_id = 'fe010000-0000-4000-8000-000000000002'
 where id = 'fe014000-0000-4000-8000-00000000000a';
select t_assert(not (admin_order_json('fe013000-0000-4000-8000-000000000001') ->> 'waitingForRider')::boolean,
  'a rider on the ready part clears it');
update order_parts set rider_id = null where id = 'fe014000-0000-4000-8000-00000000000a';

-- a held order is out of the waiting list, as it is on dispatch
update order_parts set is_held = true where id = 'fe014000-0000-4000-8000-00000000000a';
select t_assert(not (admin_order_json('fe013000-0000-4000-8000-000000000001') ->> 'waitingForRider')::boolean,
  'a held part is not waiting for a rider');
update order_parts set is_held = false where id = 'fe014000-0000-4000-8000-00000000000a';

-- the definition itself, away from any order
select t_assert(part_waiting_for_rider('delivery', 'platform_riders', 'ready', null, false),
  'ready, ours, nobody assigned: waiting');
select t_assert(not part_waiting_for_rider('delivery', 'platform_riders', 'ready',
  'fe010000-0000-4000-8000-000000000002', false), 'a rider is assigned: not waiting');
select t_assert(not part_waiting_for_rider('delivery', 'platform_riders', 'preparing', null, false),
  'not ready yet: not waiting');
select t_assert(not part_waiting_for_rider('delivery', 'own_riders', 'ready', null, false),
  'the vendor carries it: not waiting for us');
select t_assert(not part_waiting_for_rider('pickup', 'platform_riders', 'ready', null, false),
  'pickup: not waiting for a rider');
select t_assert(not part_waiting_for_rider('delivery', 'platform_riders', 'ready', null, true),
  'held: not waiting');

-- dispatch keeps its own branch: a ready part the vendor carries itself, with
-- nobody assigned, is as late as one of ours and stays at the 15-minute limit
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fe013000-0000-4000-8000-000000000002', 'fe010000-0000-4000-8000-000000000002', 3000, 1000, 4000);
insert into order_parts (id, order_id, vendor_id, delivery_mode, flow_code, items_total, commission_pct) values
  ('fe014000-0000-4000-8000-00000000000c', 'fe013000-0000-4000-8000-000000000002',
   'fe011000-0000-4000-8000-00000000000a', 'own_riders', 'delivery_own_rider', 3000, 20);
update order_parts set status_code = 'ready' where id = 'fe014000-0000-4000-8000-00000000000c';
insert into order_events (order_id, part_id, status_code, actor_id, actor_role, at) values
  ('fe013000-0000-4000-8000-000000000002', 'fe014000-0000-4000-8000-00000000000c', 'ready',
   'fe010000-0000-4000-8000-000000000001', 'vendor_staff', now() - interval '20 minutes');

select t_assert((select round((r ->> 'stuck_over_min')::numeric)
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fe014000-0000-4000-8000-00000000000c')
             = 20 - coalesce(setting_num('stuck_ready_min'), 15),
  'a ready part the vendor carries, with nobody assigned, is late after 15 minutes as before');
-- and the class the shared definition does cover, through the same call site
insert into order_parts (id, order_id, vendor_id, delivery_mode, flow_code, items_total, commission_pct) values
  ('fe014000-0000-4000-8000-00000000000d', 'fe013000-0000-4000-8000-000000000001',
   'fe011000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 1000, 20);
update order_parts set status_code = 'ready' where id = 'fe014000-0000-4000-8000-00000000000d';
insert into order_events (order_id, part_id, status_code, actor_id, actor_role, at) values
  ('fe013000-0000-4000-8000-000000000001', 'fe014000-0000-4000-8000-00000000000d', 'ready',
   'fe010000-0000-4000-8000-000000000001', 'vendor_staff', now() - interval '20 minutes');

select t_assert((select round((r ->> 'stuck_over_min')::numeric)
                   from jsonb_array_elements(admin_stuck_orders() -> 'rows') r
                  where r ->> 'part_id' = 'fe014000-0000-4000-8000-00000000000d')
             = 20 - coalesce(setting_num('stuck_ready_min'), 15),
  'a ready platform part with nobody assigned is late after 15 minutes too');

rollback;
