-- 0132: a bag a rider already delivered does not hold the order against others.
--
-- 0121 hid an order from the pool, and refused a claim on it, as soon as any bag
-- of it had a rider, without asking whether that rider had finished. A delivered
-- bag is terminal, so its rider is not on the order any more, and the bag left
-- behind reached nobody. Self-contained: ids use the fd9a prefix, and it rolls
-- back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fd9a0000-0000-4000-8000-000000000001'),
  ('fd9a0000-0000-4000-8000-000000000002'),
  ('fd9a0000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name) values
  ('fd9a0000-0000-4000-8000-000000000001', 'google', true, 'Customer 132'),
  ('fd9a0000-0000-4000-8000-000000000002', 'google', true, 'Rider One 132'),
  ('fd9a0000-0000-4000-8000-000000000003', 'google', true, 'Rider Two 132');
insert into user_roles (user_id, role, status) values
  ('fd9a0000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fd9a0000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fd9a0000-0000-4000-8000-000000000002', true, null),
  ('fd9a0000-0000-4000-8000-000000000003', true, null);
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fd9ab000-0000-4000-8000-00000000000a', 'market', 'db132-a', '{"en": "A"}', 'active', 'platform_riders'),
  ('fd9ab000-0000-4000-8000-00000000000b', 'market', 'db132-b', '{"en": "B"}', 'active', 'platform_riders');

-- order 1: the first bag delivered by rider one, the second bag ready and free
-- order 2: the first bag still open with rider one, the second bag ready
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fd9a3000-0000-4000-8000-000000000001', 'fd9a0000-0000-4000-8000-000000000001', 6000, 2500, 8500),
  ('fd9a3000-0000-4000-8000-000000000002', 'fd9a0000-0000-4000-8000-000000000001', 6000, 2500, 8500);
insert into order_parts (id, order_id, vendor_id, delivery_mode, flow_code, items_total,
                         commission_pct, prep_time_min, needs_preparation) values
  ('fd9a4000-0000-4000-8000-000000000001', 'fd9a3000-0000-4000-8000-000000000001',
   'fd9ab000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 1000, 20, 20, false),
  ('fd9a4000-0000-4000-8000-000000000002', 'fd9a3000-0000-4000-8000-000000000001',
   'fd9ab000-0000-4000-8000-00000000000b', 'platform_riders', 'delivery_platform', 5000, 20, 20, true),
  ('fd9a4000-0000-4000-8000-000000000003', 'fd9a3000-0000-4000-8000-000000000002',
   'fd9ab000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 1000, 20, 20, false),
  ('fd9a4000-0000-4000-8000-000000000004', 'fd9a3000-0000-4000-8000-000000000002',
   'fd9ab000-0000-4000-8000-00000000000b', 'platform_riders', 'delivery_platform', 5000, 20, 20, true);

update order_parts set status_code = 'delivered', accepted_at = now() - interval '40 minutes',
                      ready_at = now() - interval '35 minutes',
                      rider_id = 'fd9a0000-0000-4000-8000-000000000002'
 where id = 'fd9a4000-0000-4000-8000-000000000001';
update order_parts set status_code = 'picked_up', accepted_at = now() - interval '20 minutes',
                      ready_at = now() - interval '15 minutes',
                      rider_id = 'fd9a0000-0000-4000-8000-000000000002'
 where id = 'fd9a4000-0000-4000-8000-000000000003';
update order_parts set status_code = 'ready', accepted_at = now() - interval '10 minutes',
                      ready_at = now() - interval '5 minutes'
 where id in ('fd9a4000-0000-4000-8000-000000000002', 'fd9a4000-0000-4000-8000-000000000004');

create or replace function t_fails_132(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_fails_132(text) to authenticated;

-- ===== an open bag still does =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd9a0000-0000-4000-8000-000000000003"}', false);
select t_assert(not exists (
  select 1 from jsonb_array_elements(rider_pool() -> 'orders') e
   where e ->> 'order_id' = 'fd9a3000-0000-4000-8000-000000000002'),
  'an order another rider is still carrying a bag of stays out of the pool');
select t_assert(t_fails_132($q$select rider_claim('fd9a3000-0000-4000-8000-000000000002')$q$)
                = 'rider_order:already_taken',
  'and a claim on it answers already_taken');
reset role;
select t_assert((select rider_id from order_parts where id = 'fd9a4000-0000-4000-8000-000000000004') is null,
  'the bag stays where it was: with nobody');
-- ===== the finished rider does not hold the order =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd9a0000-0000-4000-8000-000000000003"}', false);
select t_assert(exists (
  select 1 from jsonb_array_elements(rider_pool() -> 'orders') e
   where e ->> 'order_id' = 'fd9a3000-0000-4000-8000-000000000001'),
  'a bag delivered by one rider leaves the order in everyone else''s pool');
select rider_claim('fd9a3000-0000-4000-8000-000000000001');
reset role;
select t_assert((select rider_id from order_parts where id = 'fd9a4000-0000-4000-8000-000000000002')
                = 'fd9a0000-0000-4000-8000-000000000003',
  'and another rider can take the bag left in it');
select t_assert((select rider_id from order_parts where id = 'fd9a4000-0000-4000-8000-000000000001')
                = 'fd9a0000-0000-4000-8000-000000000002',
  'the delivered bag stays with the rider who delivered it');

rollback;
