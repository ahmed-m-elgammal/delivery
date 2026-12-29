-- 0374: changing the rider on a two-bag order stops at pickup, for the whole
-- order, or it does not happen at all.
--
-- rules-v1 Q52 (delegated by Ali, 51996583): "one rider per part. Admin can
-- reassign from the live board, and the reassignment stops at pickup: once a
-- bag is picked up or on the way the cash it collects follows the rider holding
-- it, so the admin's call is refused rather than moving it."
--
-- The defect this holds down: admin_assign_rider (0137) skipped a picked-up bag
-- one bag at a time and moved the rest, so on a two-bag order with one bag in a
-- rider's hands the call half-applied. The bag on the counter went to the new
-- rider and the bag the old rider was carrying stayed his: one order, two
-- riders, and a console that said the rider had been changed. The card offered
-- it because the order's status is the earliest open step (0026), so a bag at
-- ready beside a bag at picked_up reads 'ready' and nothing in the row said a
-- bag was already in a hand.
--
-- Three orders, one rider change each, so the fix cannot be "block everything":
--   two bags, one picked up          -> refused, and nothing moves
--   one bag, not picked up           -> moves, the case the change exists for
--   two bags, both on the counter    -> both move, together
--
-- Self-contained: every user, vendor and order is created here on ids no other
-- file uses (fda0), and it rolls back.

reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

create or replace function t_ao374(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_ao374(text) to authenticated;

insert into auth.users (id) values
  ('fda03740-0000-4000-8000-000000000001'),
  ('fda03740-0000-4000-8000-0000000000a1'),
  ('fda03740-0000-4000-8000-0000000000b1'),
  ('fda03740-0000-4000-8000-0000000000b2');
insert into users (id, auth_provider, display_name, phone) values
  ('fda03740-0000-4000-8000-000000000001', 'google', 'Cust 368', '01000046801'),
  ('fda03740-0000-4000-8000-0000000000a1', 'google', 'Admin 368', null),
  ('fda03740-0000-4000-8000-0000000000b1', 'google', 'Rider 368 One', '01000046811'),
  ('fda03740-0000-4000-8000-0000000000b2', 'google', 'Rider 368 Two', '01000046812');
insert into user_roles (user_id, role, status) values
  ('fda03740-0000-4000-8000-0000000000a1', 'admin', 'approved'),
  ('fda03740-0000-4000-8000-0000000000b1', 'rider', 'approved'),
  ('fda03740-0000-4000-8000-0000000000b2', 'rider', 'approved');
insert into riders (user_id, vendor_id, is_online) values
  ('fda03740-0000-4000-8000-0000000000b1', null, true),
  ('fda03740-0000-4000-8000-0000000000b2', null, true);
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fda0b000-0000-4000-8000-00000000000a', 'market', 'sb368-a', '{"en": "A 368"}', 'active', 'platform_riders'),
  ('fda0b000-0000-4000-8000-00000000000b', 'market', 'sb368-b', '{"en": "B 368"}', 'active', 'platform_riders');

-- three orders: two bags with one in a hand, one bag on the counter, two bags
-- both on the counter
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fda03000-0000-4000-8000-000000000001', 'fda03740-0000-4000-8000-000000000001', 6000, 2500, 8500),
  ('fda03000-0000-4000-8000-000000000002', 'fda03740-0000-4000-8000-000000000001', 5000, 2500, 7500),
  ('fda03000-0000-4000-8000-000000000003', 'fda03740-0000-4000-8000-000000000001', 6000, 2500, 8500);
insert into order_parts (id, order_id, vendor_id, delivery_mode, flow_code, fulfilment,
                         items_total, commission_pct, prep_time_min, needs_preparation) values
  ('fda04000-0000-4000-8000-000000000001', 'fda03000-0000-4000-8000-000000000001',
   'fda0b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 'delivery', 1000, 20, 20, false),
  ('fda04000-0000-4000-8000-000000000002', 'fda03000-0000-4000-8000-000000000001',
   'fda0b000-0000-4000-8000-00000000000b', 'platform_riders', 'delivery_platform', 'delivery', 5000, 20, 20, true),
  ('fda04000-0000-4000-8000-000000000003', 'fda03000-0000-4000-8000-000000000002',
   'fda0b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 'delivery', 5000, 20, 20, true),
  ('fda04000-0000-4000-8000-000000000004', 'fda03000-0000-4000-8000-000000000003',
   'fda0b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 'delivery', 1000, 20, 20, false),
  ('fda04000-0000-4000-8000-000000000005', 'fda03000-0000-4000-8000-000000000003',
   'fda0b000-0000-4000-8000-00000000000b', 'platform_riders', 'delivery_platform', 'delivery', 5000, 20, 20, true);

-- order 1: rider one carries the bottle (picked up) and the dish is ready on
-- the counter; both bags are his, the way 0130 leaves them
update order_parts set status_code = 'picked_up', rider_id = 'fda03740-0000-4000-8000-0000000000b1'
 where id = 'fda04000-0000-4000-8000-000000000001';
update order_parts set status_code = 'ready', rider_id = 'fda03740-0000-4000-8000-0000000000b1'
 where id = 'fda04000-0000-4000-8000-000000000002';
-- order 2: one bag, ready, rider one, nothing in his hands yet
update order_parts set status_code = 'ready', rider_id = 'fda03740-0000-4000-8000-0000000000b1'
 where id = 'fda04000-0000-4000-8000-000000000003';
-- order 3: two bags, both ready, both rider one, nothing in his hands yet
update order_parts set status_code = 'ready', rider_id = 'fda03740-0000-4000-8000-0000000000b1'
 where id in ('fda04000-0000-4000-8000-000000000004', 'fda04000-0000-4000-8000-000000000005');
update orders o set derived_status = derive_order_status(o.id);

-- ---------------------------------------------------------------------------
-- 1. two bags, one in a hand: the whole change is refused and nothing moves
-- ---------------------------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda03740-0000-4000-8000-0000000000a1"}', false);
select t_assert(t_ao374($q$select admin_assign_rider('fda03000-0000-4000-8000-000000000001',
  'fda03740-0000-4000-8000-0000000000b2')$q$) = 'admin_orders:already_picked_up',
  'a bag of the order is in a rider''s hands, so the change is refused rather than half applied');
reset role;
select t_assert((select rider_id from order_parts where id = 'fda04000-0000-4000-8000-000000000001')
                = 'fda03740-0000-4000-8000-0000000000b1',
  'the bag he is carrying stays his');
select t_assert((select rider_id from order_parts where id = 'fda04000-0000-4000-8000-000000000002')
                = 'fda03740-0000-4000-8000-0000000000b1',
  'and the bag on the counter is not moved out from under the order either');
select t_assert(not exists (select 1 from dispatch_offers
                             where rider_id = 'fda03740-0000-4000-8000-0000000000b2'),
  'the refused rider is offered nothing');
select t_assert(not exists (select 1 from audit_log
                             where action = 'admin_assign_rider'
                               and row_id = 'fda03000-0000-4000-8000-000000000001'),
  'and the trail records no assignment that did not happen');

-- the card's own reading of order 1: the earliest open bag is the ready one, so
-- the status alone never said a bag was already in a hand
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda03740-0000-4000-8000-0000000000a1"}', false);
select t_assert(admin_order_row('fda03000-0000-4000-8000-000000000001') ->> 'statusCode' = 'ready',
  'the two-bag order with one bag in a hand reads ready, which is why the card offered the change');
select t_assert((admin_order_row('fda03000-0000-4000-8000-000000000001') ->> 'anyBagPickedUp')::boolean,
  'and the card says a bag of it is already picked up');
select t_assert((admin_order_row('fda03000-0000-4000-8000-000000000002') ->> 'anyBagPickedUp')::boolean = false,
  'a one-bag order on the counter says no bag is picked up');
select t_assert((admin_order_row('fda03000-0000-4000-8000-000000000003') ->> 'anyBagPickedUp')::boolean = false,
  'a two-bag order with both bags on the counter says the same');

-- ---------------------------------------------------------------------------
-- 2. one bag, nothing picked up: the change still works
-- ---------------------------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda03740-0000-4000-8000-0000000000a1"}', false);
select t_assert(admin_assign_rider('fda03000-0000-4000-8000-000000000002',
  'fda03740-0000-4000-8000-0000000000b2') -> 'rider' ->> 'name' = 'Rider 368 Two',
  'a one-bag order still moves to another rider');
reset role;
select t_assert((select rider_id from order_parts where id = 'fda04000-0000-4000-8000-000000000003')
                = 'fda03740-0000-4000-8000-0000000000b2',
  'the bag moved');
select t_assert((select count(*) from dispatch_offers
                  where part_id = 'fda04000-0000-4000-8000-000000000003' and answer = 'accepted') = 1,
  'with one accepted offer, not two');
select t_assert((select count(*) from audit_log
                  where action = 'admin_assign_rider'
                    and row_id = 'fda03000-0000-4000-8000-000000000002'
                    and (diff ->> 'parts')::int = 1) = 1,
  'and one audit row naming the one bag it moved');

-- ---------------------------------------------------------------------------
-- 3. two bags, both on the counter: both move, together
-- ---------------------------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda03740-0000-4000-8000-0000000000a1"}', false);
select t_assert(admin_assign_rider('fda03000-0000-4000-8000-000000000003',
  'fda03740-0000-4000-8000-0000000000b2') -> 'rider' ->> 'name' = 'Rider 368 Two',
  'a two-bag order with nothing picked up still takes the new rider');
reset role;
select t_assert((select count(*) from order_parts
                  where order_id = 'fda03000-0000-4000-8000-000000000003'
                    and rider_id = 'fda03740-0000-4000-8000-0000000000b2') = 2,
  'both bags are the new rider''s');
select t_assert((select count(*) from audit_log
                  where action = 'admin_assign_rider'
                    and row_id = 'fda03000-0000-4000-8000-000000000003'
                    and (diff ->> 'parts')::int = 2) = 1,
  'and the trail says both bags moved, so nobody is left pointing at one');

rollback;
