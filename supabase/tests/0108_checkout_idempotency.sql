-- 0108: a retried checkout lands on the order it already placed.
--
-- One session on purpose. The two-session case - two simultaneous calls with one
-- key - cannot run inside the suite's single rolled-back transaction, so it
-- lives in tools/test_checkout_idempotency.sh with the rest of the concurrency
-- work, wired into CI separately. Everything here is one session.
--
-- Roles matter here. The calls run as authenticated, because that is who calls
-- place_order, but order_requests and audit_log are RLS-protected with no
-- policies: only the security-definer function may touch them. So every
-- assertion about those two tables runs as the owner (reset role), or it would
-- read zero rows and pass for the wrong reason.
--
-- Fixtures use the 9a prefix so nothing collides with 028's f8 fixtures.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
-- the settings the assertions depend on, set explicitly rather than inherited
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = null where key = 'delivery_range_km';

insert into auth.users (id) values
  ('9a000000-0000-4000-8000-000000000001'), ('9a000000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete) values
  ('9a000000-0000-4000-8000-000000000001', 'google', true),
  ('9a000000-0000-4000-8000-000000000002', 'google', true);
insert into addresses (id, user_id, line, phone, location) values
  ('9a100000-0000-4000-8000-000000000001', '9a000000-0000-4000-8000-000000000001', 'Key street A', '01000000091', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)')),
  ('9a100000-0000-4000-8000-000000000002', '9a000000-0000-4000-8000-000000000002', 'Key street B', '01000000092', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('9ab00000-0000-4000-8000-00000000000a', 'restaurant', 'idem-a', '{"ar": "أ", "en": "A"}', 'active', 'platform_riders');
insert into vendor_branches (vendor_id, name, prep_time_min)
  values ('9ab00000-0000-4000-8000-00000000000a', 'main', 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b
   cross join generate_series(0, 6) w
   where b.vendor_id = '9ab00000-0000-4000-8000-00000000000a';
insert into items (id, vendor_id, name, is_available, sold_by_weight) values
  ('9ac00000-0000-4000-8000-00000000000a', '9ab00000-0000-4000-8000-00000000000a', '{"ar": "طبق"}', true, false);
insert into item_variants (id, item_id, label, price, is_available) values
  ('9ad00000-0000-4000-8000-00000000000a', '9ac00000-0000-4000-8000-00000000000a', '{}', 10000, true);

-- result holders, created before any role switch
create temp table k1 (id uuid);
create temp table k2 (id uuid);
create temp table k3 (id uuid);
create temp table k4 (id uuid);
create temp table kb (id uuid);
create temp table k5 (id uuid);
create temp table k6 (id uuid);
create temp table k7 (id uuid);
grant all on k1, k2, k3, k4, kb, k5, k6, k7 to authenticated;

-- ===== customer A: the first call, then the same call again =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"9a000000-0000-4000-8000-000000000001"}', false);
insert into k1 select place_order(
  '9a100000-0000-4000-8000-000000000001',
  '[{"variant_id": "9ad00000-0000-4000-8000-00000000000a", "quantity": 1}]'::jsonb,
  null, 'delivery', 'key-A1');
reset role;
select t_assert((select count(*) from orders where customer_id = '9a000000-0000-4000-8000-000000000001') = 1,
  'the first call places one order');
select t_assert((select count(*) from order_requests
                  where customer_id = '9a000000-0000-4000-8000-000000000001' and idempotency_key = 'key-A1') = 1,
  'the claim row is written in the same call as the order');
select t_assert((select r.order_id from order_requests r
                  where r.customer_id = '9a000000-0000-4000-8000-000000000001' and r.idempotency_key = 'key-A1')
                = (select id from k1),
  'the claim points at the order the call returned');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"9a000000-0000-4000-8000-000000000001"}', false);
insert into k2 select place_order(
  '9a100000-0000-4000-8000-000000000001',
  '[{"variant_id": "9ad00000-0000-4000-8000-00000000000a", "quantity": 1}]'::jsonb,
  null, 'delivery', 'key-A1');
reset role;
select t_assert((select id from k2) = (select id from k1),
  'a retry with the same key returns the order it already placed');
select t_assert((select count(*) from orders where customer_id = '9a000000-0000-4000-8000-000000000001') = 1,
  'a retry places no second order');
select t_assert((select count(*) from order_requests where customer_id = '9a000000-0000-4000-8000-000000000001') = 1,
  'a retry adds no second claim row');

-- a retry answers even when the checkout would fail now: the claim is the first
-- thing the function does, before any validation. The vendor is closed for this
-- block, which a fresh key is refused for below, so the closure is real.
update branch_hours
   set opens = (now() at time zone 'Africa/Cairo')::time + interval '2 hours',
       closes = (now() at time zone 'Africa/Cairo')::time + interval '3 hours'
 where branch_id = (select id from vendor_branches
                     where vendor_id = '9ab00000-0000-4000-8000-00000000000a');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"9a000000-0000-4000-8000-000000000001"}', false);
insert into k3 select place_order(
  '9a100000-0000-4000-8000-000000000001',
  '[{"variant_id": "9ad00000-0000-4000-8000-00000000000a", "quantity": 1}]'::jsonb,
  null, 'delivery', 'key-A1');
reset role;
select t_assert((select id from k3) = (select id from k1),
  'a retry answers even when the vendor is closed now');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"9a000000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms($q$select place_order(
    '9a100000-0000-4000-8000-000000000001',
    '[{"variant_id": "9ad00000-0000-4000-8000-00000000000a", "quantity": 1}]'::jsonb,
    null, 'delivery', 'key-CLOSED')$q$) = 'place_order:vendor_closed',
  'a fresh key while the vendor is closed is refused, so the closure was real');
reset role;
update branch_hours set opens = '00:00', closes = '00:00'
 where branch_id = (select id from vendor_branches
                     where vendor_id = '9ab00000-0000-4000-8000-00000000000a');

-- ===== a different key is a new order: ordering twice is normal =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"9a000000-0000-4000-8000-000000000001"}', false);
insert into k4 select place_order(
  '9a100000-0000-4000-8000-000000000001',
  '[{"variant_id": "9ad00000-0000-4000-8000-00000000000a", "quantity": 1}]'::jsonb,
  null, 'delivery', 'key-A2');
reset role;
select t_assert((select id from k4) <> (select id from k1),
  'a different key places a new order');
select t_assert((select count(*) from orders where customer_id = '9a000000-0000-4000-8000-000000000001') = 2,
  'two keys, two orders');

-- ===== another customer's key is their own order, never A's =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"9a000000-0000-4000-8000-000000000002"}', false);
insert into kb select place_order(
  '9a100000-0000-4000-8000-000000000002',
  '[{"variant_id": "9ad00000-0000-4000-8000-00000000000a", "quantity": 1}]'::jsonb,
  null, 'delivery', 'key-A1');
reset role;
select t_assert((select id from kb) <> (select id from k1),
  'a key that belongs to another customer gets its own order');
select t_assert((select count(*) from orders where customer_id = '9a000000-0000-4000-8000-000000000002') = 1,
  'the other customer gets exactly one order of their own');
select t_assert((select count(*) from orders where customer_id = '9a000000-0000-4000-8000-000000000001') = 2,
  'their call places nothing for the first customer');
select t_assert((select count(*) from order_requests where idempotency_key = 'key-A1') = 2,
  'the key is scoped by customer: two claims, one each');

-- ===== no key behaves as before, and says so once =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"9a000000-0000-4000-8000-000000000001"}', false);
insert into k5 select place_order(
  '9a100000-0000-4000-8000-000000000001',
  '[{"variant_id": "9ad00000-0000-4000-8000-00000000000a", "quantity": 1}]'::jsonb);
reset role;
select t_assert((select count(*) from orders where customer_id = '9a000000-0000-4000-8000-000000000001') = 3,
  'a call with no key still places an order');
select t_assert((select count(*) from order_requests where customer_id = '9a000000-0000-4000-8000-000000000001') = 2,
  'a call with no key writes no claim');
select t_assert((select count(*) from audit_log
                  where action = 'place_order_without_idempotency_key'
                    and actor_id = '9a000000-0000-4000-8000-000000000001') = 1,
  'a call with no key is recorded once, so we can see which clients still send none');

-- a blank key is no key, not a key made of spaces
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"9a000000-0000-4000-8000-000000000001"}', false);
insert into k6 select place_order(
  '9a100000-0000-4000-8000-000000000001',
  '[{"variant_id": "9ad00000-0000-4000-8000-00000000000a", "quantity": 1}]'::jsonb,
  null, 'delivery', '   ');
reset role;
select t_assert((select count(*) from orders where customer_id = '9a000000-0000-4000-8000-000000000001') = 4,
  'a blank key behaves like no key');
select t_assert((select count(*) from order_requests where customer_id = '9a000000-0000-4000-8000-000000000001') = 2,
  'a blank key writes no claim');
select t_assert((select count(*) from audit_log
                  where action = 'place_order_without_idempotency_key'
                    and actor_id = '9a000000-0000-4000-8000-000000000001') = 2,
  'a blank key is recorded like a missing one');

-- ===== a checkout that fails does not burn its key =====
-- the claim and the order commit together: the claim is written first, so a
-- failure after it must roll it back, or the retry would be handed an order id
-- that never existed
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"9a000000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms($q$insert into k7 select place_order(
    '9a100000-0000-4000-8000-000000000001',
    '[{"variant_id": "9ad00000-0000-4000-8000-0000000000ff", "quantity": 1}]'::jsonb,
    null, 'delivery', 'key-A3')$q$) = 'place_order:item_not_found',
  'a variant that does not exist is refused');
reset role;
select t_assert((select count(*) from order_requests
                  where customer_id = '9a000000-0000-4000-8000-000000000001' and idempotency_key = 'key-A3') = 0,
  'the refused checkout left no claim behind');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"9a000000-0000-4000-8000-000000000001"}', false);
insert into k7 select place_order(
  '9a100000-0000-4000-8000-000000000001',
  '[{"variant_id": "9ad00000-0000-4000-8000-00000000000a", "quantity": 1}]'::jsonb,
  null, 'delivery', 'key-A3');
reset role;
select t_assert((select count(*) from orders where customer_id = '9a000000-0000-4000-8000-000000000001') = 5,
  'the retry of a refused checkout places its order');

-- ===== the claims and the orders agree =====
select t_assert(not exists (
    select 1 from order_requests r left join orders o on o.id = r.order_id where o.id is null),
  'every claim points at an order that exists');
select t_assert((select count(*) from order_requests r
                  join orders o on o.id = r.order_id
                 where o.customer_id <> r.customer_id) = 0,
  'no claim points at another customer''s order');
rollback;
