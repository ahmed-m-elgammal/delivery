-- 0109 edges: the two cases that need their own fixtures, kept out of the main
-- file so neither grows past the 350-line cap.
--
-- Holds down: the order whose delivery fee is already on the ledger promises
-- the waiting bag only and names no second fee; a bag a rider has already
-- delivered does not hold the order against anyone, so the bag still waiting in
-- it does reach the pool (0132, which reversed what this file used to pin); and
-- the claim takes the waiting bags and leaves the ones that are not waiting
-- where they are.
--
-- Self-contained on purpose. tools/run_db_tests.sh gives every test file its
-- own psql session, so the rows 0109's file inserts are gone by the time this
-- one runs; and the runners that keep the suite in one transaction would hit a
-- duplicate key if this file reused 0109's ids. So every user, vendor and
-- branch below is created here, on ids 0109 does not use (users 1..8 there,
-- b..d here; orders 1..a there, b..d here; parts 1..c there, d..12 here).
reset role;
begin;

create or replace function t_act_edge(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;

-- fixture: b the customer, c the rider who reads the pool, d the rider already
-- holding the delivered bag on the first order
insert into auth.users (id) values
  ('fc100000-0000-4000-8000-00000000000b'),
  ('fc100000-0000-4000-8000-00000000000c'),
  ('fc100000-0000-4000-8000-00000000000d');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc100000-0000-4000-8000-00000000000b', 'google', true, 'Edge Customer', '01099999999'),
  ('fc100000-0000-4000-8000-00000000000c', 'google', true, 'Rider C', '0100000000c'),
  ('fc100000-0000-4000-8000-00000000000d', 'google', true, 'Rider D', '0100000000d');
insert into user_roles (user_id, role, status) values
  ('fc100000-0000-4000-8000-00000000000c', 'rider', 'approved'),
  ('fc100000-0000-4000-8000-00000000000d', 'rider', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fc101000-0000-4000-8000-00000000000b', 'restaurant', 'edge-v',
   '{"ar": "مطعم", "en": "Edge Vendor"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones, location) values
  ('fc102000-0000-4000-8000-00000000000c', 'fc101000-0000-4000-8000-00000000000b',
   'Near', 'Near St', array['0222222222'], ST_GeogFromText('SRID=4326;POINT(31.21 30.00)')),
  ('fc102000-0000-4000-8000-00000000000d', 'fc101000-0000-4000-8000-00000000000b',
   'Far', 'Far St', array['0222222223'], ST_GeogFromText('SRID=4326;POINT(31.30 30.00)'));
insert into riders (user_id, is_online, vendor_id) values
  ('fc100000-0000-4000-8000-00000000000c', true, null),
  ('fc100000-0000-4000-8000-00000000000d', true, null);

-- ===== the order's fee already written: the card promises food only =====
-- (a) one bag delivered, one still waiting. The delivered bag is terminal, so
--     its rider is not on the order any more and the order reaches a rider's
--     list for the bag left in it (0132). The fee went on the ledger when that
--     first bag was delivered, through the function production uses, so the
--     card for this order must promise the waiting bag only.
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable,
                    needs_confirmation_call)
  values
  ('fc103000-0000-4000-8000-00000000000b', 'fc100000-0000-4000-8000-00000000000b',
   '12 Nile St', '01099999999', 8000, 3125, 0, 11125, false),
  ('fc103000-0000-4000-8000-00000000000c', 'fc100000-0000-4000-8000-00000000000b',
   '12 Nile St', '01099999999', 8000, 3125, 0, 11125, false);
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                         fulfilment, status_code, items_total, vendor_discount,
                         promo_discount, rider_id, ready_at, commission_pct) values
  ('fc104000-0000-4000-8000-00000000000d', 'fc103000-0000-4000-8000-00000000000b',
   'fc101000-0000-4000-8000-00000000000b', 'fc102000-0000-4000-8000-00000000000c',
   'delivery_platform', 'platform_riders', 'delivery', 'delivered', 4000, 0, 0,
   'fc100000-0000-4000-8000-00000000000d', now(), 20),
  ('fc104000-0000-4000-8000-00000000000e', 'fc103000-0000-4000-8000-00000000000b',
   'fc101000-0000-4000-8000-00000000000b', 'fc102000-0000-4000-8000-00000000000c',
   'delivery_platform', 'platform_riders', 'delivery', 'ready', 4000, 0, 0,
   null, now(), 20),
  -- (b) a refused bag and the order's refusal fee on the ledger, one bag still
  --     waiting: the shape that does reach the card with the fee already
  --     written. 0024 order_fee_ledgered reads exactly this row.
  ('fc104000-0000-4000-8000-00000000000f', 'fc103000-0000-4000-8000-00000000000c',
   'fc101000-0000-4000-8000-00000000000b', 'fc102000-0000-4000-8000-00000000000c',
   'delivery_platform', 'platform_riders', 'delivery', 'cancelled', 4000, 0, 0,
   null, now(), 20),
  ('fc104000-0000-4000-8000-000000000010', 'fc103000-0000-4000-8000-00000000000c',
   'fc101000-0000-4000-8000-00000000000b', 'fc102000-0000-4000-8000-00000000000c',
   'delivery_platform', 'platform_riders', 'delivery', 'ready', 4000, 0, 0,
   null, now(), 20);
insert into ledger_entries (account_type, account_id, order_id, part_id, entry_type, amount)
  values ('customer', 'fc100000-0000-4000-8000-00000000000b',
          'fc103000-0000-4000-8000-00000000000c',
          'fc104000-0000-4000-8000-00000000000f', 'refusal_fee', 3125);
-- order b's delivery, ledgered the way a real one is: the rider's cash, the
-- food each vendor is owed and the platform's fee, written by the same function
-- the delivered transition calls. A fixture that skipped it left a delivered
-- platform part with no fee on the ledger, which production cannot produce.
select record_delivery_ledger('fc103000-0000-4000-8000-00000000000b');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-00000000000c"}', false);
-- 0132 changed this one: a delivered bag is terminal, so its rider is not on
-- the order any more and the bag still waiting in it reaches the pool
select t_assert(exists (
         select 1 from jsonb_array_elements(rider_pool() -> 'orders') e
          where e ->> 'order_id' = 'fc103000-0000-4000-8000-00000000000b'),
  'a delivered bag does not hold the order: the bag left in it reaches the pool');
select t_assert(exists (
         select 1 from jsonb_array_elements(rider_pool() -> 'orders') e
          where e ->> 'order_id' = 'fc103000-0000-4000-8000-00000000000c'),
  'a refused bag does not, so the order whose fee is already written is in the pool');
select t_assert(
  (select (e ->> 'cash_piasters')::int from jsonb_array_elements(rider_pool() -> 'orders') e
    where e ->> 'order_id' = 'fc103000-0000-4000-8000-00000000000c') = 4000
  and (select (e ->> 'delivery_fee_collected')::boolean
         from jsonb_array_elements(rider_pool() -> 'orders') e
        where e ->> 'order_id' = 'fc103000-0000-4000-8000-00000000000c'),
  'the fee is already on the ledger, so the card promises the waiting bag only and names no second fee');

-- ===== the fee is inside the collect figure, to the piaster =====
-- The card's cash is the waiting bags plus the order's one delivery fee. This
-- order's fee is a single piaster, so a card that dropped the fee would read
-- 4000 and the card that adds it reads 4001. The two answers are one apart,
-- which is the whole point: a test whose fee is large can pass on a rounded or
-- recomputed figure, and this one cannot.
reset role;
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable,
                    needs_confirmation_call)
  values ('fc103000-0000-4000-8000-00000000000e', 'fc100000-0000-4000-8000-00000000000b',
          '12 Nile St', '01099999999', 4000, 1, 0, 4001, false);
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                         fulfilment, status_code, items_total, vendor_discount,
                         promo_discount, rider_id, ready_at, commission_pct) values
  ('fc104000-0000-4000-8000-000000000013', 'fc103000-0000-4000-8000-00000000000e',
   'fc101000-0000-4000-8000-00000000000b', 'fc102000-0000-4000-8000-00000000000c',
   'delivery_platform', 'platform_riders', 'delivery', 'ready', 4000, 0, 0,
   null, now(), 20);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-00000000000c"}', false);
select t_assert(
  (select (e ->> 'cash_piasters')::int from jsonb_array_elements(rider_pool() -> 'orders') e
    where e ->> 'order_id' = 'fc103000-0000-4000-8000-00000000000e') = 4001
  and not (select (e ->> 'delivery_fee_collected')::boolean
             from jsonb_array_elements(rider_pool() -> 'orders') e
            where e ->> 'order_id' = 'fc103000-0000-4000-8000-00000000000e'),
  'the fee is inside the collect figure: 4000 of food plus a 1 piaster fee is 4001, and a card that dropped the fee would say 4000');

-- ===== the claim takes the waiting bags and no others =====
-- The pre-checks and the expected count alone do not prove the claim's UPDATE
-- filters. Drop part_waiting_for_rider from that UPDATE and a claim on this
-- order takes both bags, comes up one short of what it expected and refuses,
-- so a test that only asserted the refusal would pass either way. This asserts
-- the bags themselves.
reset role;
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable,
                    needs_confirmation_call)
  values ('fc103000-0000-4000-8000-00000000000d', 'fc100000-0000-4000-8000-00000000000b',
          '12 Nile St', '01099999999', 8000, 3125, 0, 11125, false);
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                         fulfilment, status_code, items_total, vendor_discount,
                         promo_discount, rider_id, ready_at, commission_pct) values
  ('fc104000-0000-4000-8000-000000000011', 'fc103000-0000-4000-8000-00000000000d',
   'fc101000-0000-4000-8000-00000000000b', 'fc102000-0000-4000-8000-00000000000d',
   'delivery_platform', 'platform_riders', 'delivery', 'ready', 4000, 0, 0,
   null, now(), 20),
  ('fc104000-0000-4000-8000-000000000012', 'fc103000-0000-4000-8000-00000000000d',
   'fc101000-0000-4000-8000-00000000000b', 'fc102000-0000-4000-8000-00000000000d',
   'delivery_platform', 'platform_riders', 'delivery', 'preparing', 4000, 0, 0,
   null, now(), 20);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-00000000000c"}', false);
select t_assert(t_act_edge($q$select rider_claim('fc103000-0000-4000-8000-00000000000d')$q$) = 'ok',
  'a claim on an order with one waiting bag and one still preparing succeeds');
select t_assert((select rider_id from order_parts
                  where id = 'fc104000-0000-4000-8000-000000000011')
                = 'fc100000-0000-4000-8000-00000000000c',
  'it takes the waiting bag');
select t_assert((select rider_id from order_parts
                  where id = 'fc104000-0000-4000-8000-000000000012') is null,
  'and leaves the bag that is not waiting exactly where it was');

rollback;
