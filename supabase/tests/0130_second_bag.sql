-- 0130: the second bag of a mixed cart goes to the rider already on the order.
--
-- The rule makes a mixed cart the normal case: the no-prep bag is claimable at
-- placement, so a rider takes it while the kitchen still has the other bag. When
-- that bag goes ready the pool has dropped the order for everyone (0121) and the
-- rider holding the first bag is at the claim cap, which counts orders. This
-- holds down the fix: the bag joins the rider on the order when it goes ready.
--
-- Self-contained: every user, vendor and order is created here on ids no other
-- file uses (fd98), and it rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fd980000-0000-4000-8000-000000000001'),
  ('fd980000-0000-4000-8000-000000000002'),
  ('fd980000-0000-4000-8000-000000000003'),
  ('fd980000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name) values
  ('fd980000-0000-4000-8000-000000000001', 'google', true, 'Customer 098'),
  ('fd980000-0000-4000-8000-000000000002', 'google', true, 'Rider 098'),
  ('fd980000-0000-4000-8000-000000000003', 'google', true, 'Staff A 098'),
  ('fd980000-0000-4000-8000-000000000004', 'google', true, 'Staff B 098');
insert into user_roles (user_id, role, status) values
  ('fd980000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fd980000-0000-4000-8000-000000000003', 'vendor_staff', 'approved'),
  ('fd980000-0000-4000-8000-000000000004', 'vendor_staff', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fd980000-0000-4000-8000-000000000002', true, null);
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fd98b000-0000-4000-8000-00000000000a', 'market', 'sb98-a', '{"en": "A"}', 'active', 'platform_riders'),
  ('fd98b000-0000-4000-8000-00000000000b', 'market', 'sb98-b', '{"en": "B"}', 'active', 'platform_riders');
insert into vendor_staff (vendor_id, user_id) values
  ('fd98b000-0000-4000-8000-00000000000a', 'fd980000-0000-4000-8000-000000000003'),
  ('fd98b000-0000-4000-8000-00000000000b', 'fd980000-0000-4000-8000-000000000004');

-- the mixed cart: two vendors, one order, the bottle accepted at placement and
-- the dish the kitchen still has to make
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fd983000-0000-4000-8000-000000000001', 'fd980000-0000-4000-8000-000000000001', 6000, 2500, 8500);
insert into order_parts (id, order_id, vendor_id, delivery_mode, flow_code, items_total,
                         commission_pct, prep_time_min, needs_preparation) values
  ('fd984000-0000-4000-8000-000000000001', 'fd983000-0000-4000-8000-000000000001',
   'fd98b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 1000, 20, 20, false),
  ('fd984000-0000-4000-8000-000000000002', 'fd983000-0000-4000-8000-000000000001',
   'fd98b000-0000-4000-8000-00000000000b', 'platform_riders', 'delivery_platform', 5000, 20, 20, true);
update order_parts set status_code = 'accepted', accepted_at = now() - interval '10 minutes'
 where id = 'fd984000-0000-4000-8000-000000000001';
update order_parts set status_code = 'accepted', accepted_at = now() - interval '9 minutes'
 where id = 'fd984000-0000-4000-8000-000000000002';

-- the rider takes the bottle while the kitchen still has the dish
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd980000-0000-4000-8000-000000000002"}', false);
select t_assert((select count(*) from jsonb_array_elements(rider_claim('fd983000-0000-4000-8000-000000000001') -> 'parts')) = 1,
  'the claim takes the one bag that can be taken');
reset role;
select t_assert((select rider_id from order_parts where id = 'fd984000-0000-4000-8000-000000000001')
                = 'fd980000-0000-4000-8000-000000000002',
  'the no-prep bag is his');
select t_assert((select rider_id from order_parts where id = 'fd984000-0000-4000-8000-000000000002') is null,
  'the dish is still nobody''s: the kitchen has it');
select t_assert(rider_active_claim_count('fd980000-0000-4000-8000-000000000002') = 1,
  'one claim, one order');

-- the other kitchen marks its bag ready
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd980000-0000-4000-8000-000000000004"}', false);
select vendor_order_action('fd984000-0000-4000-8000-000000000002', 'ready');
reset role;

select t_assert((select status_code from order_parts where id = 'fd984000-0000-4000-8000-000000000002') = 'ready',
  'the dish is ready');
select t_assert((select rider_id from order_parts where id = 'fd984000-0000-4000-8000-000000000002')
                = 'fd980000-0000-4000-8000-000000000002',
  'and it joins the rider already carrying the order');
select t_assert((select answer from dispatch_offers
                  where part_id = 'fd984000-0000-4000-8000-000000000002'
                    and rider_id = 'fd980000-0000-4000-8000-000000000002') = 'accepted',
  'with the offer row a claim leaves, so dispatch counts it as assigned at ready');
select t_assert(exists (select 1 from audit_log
                         where action = 'vendor_second_bag'
                           and row_id = 'fd984000-0000-4000-8000-000000000002'
                           and diff ->> 'rider_id' = 'fd980000-0000-4000-8000-000000000002'),
  'and the ledger records it under its own action, not as a rider claim');
select t_assert(rider_active_claim_count('fd980000-0000-4000-8000-000000000002') = 1,
  'still one claim: the second bag is the same order');
select t_assert((select count(*) from notifications
                  where user_id = 'fd980000-0000-4000-8000-000000000002'
                    and part_id = 'fd984000-0000-4000-8000-000000000002'
                    and type = 'rider_second_bag'
                    and text_key = 'status.rider_second_bag') = 1,
  'and the rider is told once, in a row the push sender can carry');
select t_assert((select count(*) from notifications
                  where user_id = 'fd980000-0000-4000-8000-000000000002'
                  and type <> 'vendor_new_order') = 2,
  'two rows for the rider on this order: the assignment (0149) and the second bag, not one per bag and not one per step');
select t_assert((select count(*) from notifications
                  where user_id = 'fd980000-0000-4000-8000-000000000002'
                    and type = 'rider_assigned') = 1,
  'and the assignment row is the one 0149 writes when the first bag became his');

-- nobody else can be handed it, and it is not back in anyone's pool
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd980000-0000-4000-8000-000000000002"}', false);
select t_assert(not exists (
  select 1 from jsonb_array_elements(rider_pool() -> 'orders') e
   where e ->> 'order_id' = 'fd983000-0000-4000-8000-000000000001'),
  'the order is not in the pool: it is his');
reset role;

-- the untouched case: a bag going ready on an order with no rider stays
-- unassigned, so nothing is assigned to nobody
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fd983000-0000-4000-8000-000000000002', 'fd980000-0000-4000-8000-000000000001', 5000, 2500, 7500);
insert into order_parts (id, order_id, vendor_id, delivery_mode, flow_code, items_total,
                         commission_pct, prep_time_min, needs_preparation) values
  ('fd984000-0000-4000-8000-000000000003', 'fd983000-0000-4000-8000-000000000002',
   'fd98b000-0000-4000-8000-00000000000b', 'platform_riders', 'delivery_platform', 5000, 20, 20, true);
update order_parts set status_code = 'accepted', accepted_at = now()
 where id = 'fd984000-0000-4000-8000-000000000003';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd980000-0000-4000-8000-000000000004"}', false);
select vendor_order_action('fd984000-0000-4000-8000-000000000003', 'ready');
reset role;
select t_assert((select rider_id from order_parts where id = 'fd984000-0000-4000-8000-000000000003') is null,
  'a bag with no other bag to join stays in the pool, unassigned');
select t_assert(not exists (select 1 from dispatch_offers
                             where part_id = 'fd984000-0000-4000-8000-000000000003'),
  'and writes no offer row');
select t_assert(not exists (select 1 from notifications
                             where part_id = 'fd984000-0000-4000-8000-000000000003'
                             and type <> 'vendor_new_order'),
  'and tells no rider about a bag nobody was handed');
-- the rider who already delivered is not the rider on the order any more
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fd983000-0000-4000-8000-000000000003', 'fd980000-0000-4000-8000-000000000001', 6000, 2500, 8500);
insert into order_parts (id, order_id, vendor_id, delivery_mode, flow_code, items_total,
                         commission_pct, prep_time_min, needs_preparation) values
  ('fd984000-0000-4000-8000-000000000004', 'fd983000-0000-4000-8000-000000000003',
   'fd98b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 1000, 20, 20, false),
  ('fd984000-0000-4000-8000-000000000005', 'fd983000-0000-4000-8000-000000000003',
   'fd98b000-0000-4000-8000-00000000000b', 'platform_riders', 'delivery_platform', 5000, 20, 20, true);
update order_parts set status_code = 'delivered', accepted_at = now() - interval '40 minutes',
                      rider_id = 'fd980000-0000-4000-8000-000000000002'
 where id = 'fd984000-0000-4000-8000-000000000004';
update order_parts set status_code = 'accepted', accepted_at = now()
 where id = 'fd984000-0000-4000-8000-000000000005';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd980000-0000-4000-8000-000000000004"}', false);
select vendor_order_action('fd984000-0000-4000-8000-000000000005', 'ready');
reset role;
select t_assert((select rider_id from order_parts where id = 'fd984000-0000-4000-8000-000000000005') is null,
  'a bag whose only other bag is already delivered stays unassigned: that rider has finished');
select t_assert(not exists (select 1 from dispatch_offers
                             where part_id = 'fd984000-0000-4000-8000-000000000005'),
  'and writes no offer row either');
select t_assert(not exists (select 1 from notifications
                             where part_id = 'fd984000-0000-4000-8000-000000000005'
                             and type <> 'vendor_new_order'),
  'and tells nobody: the rider who finished is not on this order');
rollback;
