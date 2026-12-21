-- 0286: paying an order from the balance, in one call, and getting every
-- piaster back when the order is cancelled.
--
-- The wrapper is the thing that can leave an orphan order: place, then pay,
-- and a balance that moved under the customer leaves a cash order he never
-- chose. So the assertions here are about what does NOT exist afterwards - one
-- order per checkout key, no order at all when the money is not there - and
-- about the balance ending exactly where it started. Rolls back.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
grant select, insert, update, delete on all tables in schema public to authenticated;

update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = null where key = 'delivery_range_km';

insert into auth.users (id) values
  ('fc282000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete) values
  ('fc282000-0000-4000-8000-000000000001', 'google', true);
insert into addresses (id, user_id, line, phone, location) values
  ('fc282100-0000-4000-8000-000000000001', 'fc282000-0000-4000-8000-000000000001',
   'Balance street', '01000028201', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fc282200-0000-4000-8000-000000000001', 'restaurant', 't282-balance',
   '{"ar": "مطبخ", "en": "T282 Kitchen"}', 'active', 'platform_riders');
insert into vendor_branches (vendor_id, name, prep_time_min)
  values ('fc282200-0000-4000-8000-000000000001', 'main', 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b
   cross join generate_series(0, 6) w
   where b.vendor_id = 'fc282200-0000-4000-8000-000000000001';
insert into items (id, vendor_id, name, is_available, sold_by_weight) values
  ('fc282300-0000-4000-8000-000000000001', 'fc282200-0000-4000-8000-000000000001',
   '{"ar": "طبق", "en": "Platter"}', true, false);
insert into item_variants (id, item_id, label, price, is_available) values
  ('fc282400-0000-4000-8000-000000000001', 'fc282300-0000-4000-8000-000000000001', '{}', 10000, true);

-- 200 pounds of refund money, and the one line the order will carry
select customer_balance_credit('fc282000-0000-4000-8000-000000000001', 20000,
                               'refund_order', 'claim', 'fc282900-0000-4000-8000-000000000001');
create temp table o1 (id uuid);
create temp table o2 (id uuid);
-- where he starts, kept here so section 3 can compare against it: the value is
-- written before any money moves, and reading it after the payment made that
-- comparison the opposite of what its name says
create temp table before (balance bigint);
grant all on o1, o2, before to authenticated;

create or replace function t_fails_282(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_282(text, text) to authenticated;

-- ===== 1. place and pay in one call =====
select t_as_authenticated('fc282000-0000-4000-8000-000000000001');
insert into before select (customer_balance_statement() ->> 'balancePiasters')::bigint;
insert into o1 select place_order_from_balance(
  'fc282100-0000-4000-8000-000000000001',
  '[{"variant_id": "fc282400-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
  null, 'delivery', 'balance-key-1');
select t_as_authenticated('fc282000-0000-4000-8000-000000000001');
select t_assert(
  (select payment_method from orders where id = (select id from o1)) = 'balance',
  'the order is a balance order, so the rider collects nothing');
select t_assert(
  (select customer_balance_statement() ->> 'balancePiasters')::bigint
    = 20000 - (select total_payable from orders where id = (select id from o1)),
  'the balance drops by exactly the order total');
select t_assert(
  (select count(*) from customer_balance_entries
    where source_id = (select id from o1) and reason = 'order_payment') = 1,
  'one debit row, tied to the order');

-- ===== 2. the same checkout key again =====
insert into o2 select place_order_from_balance(
  'fc282100-0000-4000-8000-000000000001',
  '[{"variant_id": "fc282400-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
  null, 'delivery', 'balance-key-1');
select t_as_authenticated('fc282000-0000-4000-8000-000000000001');
select t_assert(
  (select id from o2) = (select id from o1),
  'a retried checkout answers with the order it already placed');
select t_assert(
  (select count(*) from orders where customer_id = 'fc282000-0000-4000-8000-000000000001') = 1,
  'a retried checkout places no second order');
select t_assert(
  (select customer_balance_statement() ->> 'balancePiasters')::bigint
    = 20000 - (select total_payable from orders where id = (select id from o1)),
  'and takes no second payment from the balance');

-- ===== 3. the sequence: read, pay, cancel, exactly what he started with =====
select t_as_authenticated('fc282000-0000-4000-8000-000000000001');
select cancel_order((select id from o1), 'customer changed his mind');
select t_as_authenticated('fc282000-0000-4000-8000-000000000001');
select t_assert(
  (select customer_balance_statement() ->> 'balancePiasters')::bigint
    = (select balance from before),
  'cancelling a balance order returns every piaster it took, to the piaster');
select t_assert(
  (select customer_balance_statement() ->> 'balancePiasters')::bigint = 20000,
  'which is where he started: 200 pounds');
select t_assert(
  t_fails_282($q$select cancel_order((select id from o1), 'cancel again')$q$, 'P0001'),
  'a second cancel is refused as already cancelled');
select t_as_authenticated('fc282000-0000-4000-8000-000000000001');
select t_assert(
  (select customer_balance_statement() ->> 'balancePiasters')::bigint = 20000,
  'and it does not pay him twice');

-- ===== 4. a balance that does not cover the order leaves no order at all =====
-- 200 pounds against a 125 pound order repeated 4 times would fit; the order
-- here costs more than the whole balance by carrying 30 of the 100 item
select t_assert(
  t_fails_282($q$select place_order_from_balance(
      'fc282100-0000-4000-8000-000000000001',
      '[{"variant_id": "fc282400-0000-4000-8000-000000000001", "quantity": 30}]'::jsonb,
      null, 'delivery', 'balance-key-2')$q$, '22023'),
  'an order the balance cannot cover is refused');
select t_assert(
  (select count(*) from orders where customer_id = 'fc282000-0000-4000-8000-000000000001') = 1,
  'and it leaves no order behind for someone to cancel by hand');
select t_assert(
  (select count(*) from order_requests
    where customer_id = 'fc282000-0000-4000-8000-000000000001'
      and idempotency_key = 'balance-key-2') = 0,
  'the refused attempt does not hold the key either: the customer can try again');
reset role;
rollback;
