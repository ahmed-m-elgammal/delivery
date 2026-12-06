-- 0109: the open pool and the order-level claim.
-- Holds down: the pool lists ORDERS with a bag waiting for a rider and nothing
-- else (not held, own-riders, pickup, preparing, cancelled, or partly held by
-- another rider); nearest first, null distance last; no customer data on a pool
-- card; a two-vendor order is one card and one claim taking both bags; the cap
-- counts orders and is a setting; each refusal has its own code; RLS shows open
-- parts and own parts only and is select only; admin_assign_rider still works.
-- Two sessions racing one order live in tools/test_claim_concurrency.sh.
-- Runs as the authenticated role, rolls back. Ids use the fc10 prefix.
reset role;
begin;

create or replace function t_rows_0109(p_sql text) returns int
language plpgsql as $f$
declare n int;
begin
  execute p_sql;
  get diagnostics n = row_count;
  return n;
exception when others then
  return -1;
end $f$;

create or replace function t_act_0109(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;

-- 1 customer, 2 A (online, located), 3 B (online, no location), 4 C (offline),
-- 5 D (vendor-linked), 6 plain customer, 7 admin, 8 E (online, holds nothing)
insert into auth.users (id)
  select ('fc100000-0000-4000-8000-00000000000' || i)::uuid from generate_series(1, 8) i;
insert into users (id, auth_provider, profile_complete, display_name, phone)
  select ('fc100000-0000-4000-8000-00000000000' || i)::uuid, 'google', true,
         case i when 1 then 'Pool Customer' else 'Rider ' || i end, '0100000000' || i
    from generate_series(1, 8) i;
update users set phone = '01099999999' where id = 'fc100000-0000-4000-8000-000000000001';
insert into user_roles (user_id, role, status) values
  ('fc100000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fc100000-0000-4000-8000-000000000003', 'rider', 'approved'),
  ('fc100000-0000-4000-8000-000000000004', 'rider', 'approved'),
  ('fc100000-0000-4000-8000-000000000005', 'rider', 'approved'),
  ('fc100000-0000-4000-8000-000000000007', 'admin', 'approved'),
  ('fc100000-0000-4000-8000-000000000008', 'rider', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fc101000-0000-4000-8000-00000000000a', 'restaurant', 'pool-v',
   '{"ar": "مطعم", "en": "Pool Vendor"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones, location) values
  ('fc102000-0000-4000-8000-00000000000a', 'fc101000-0000-4000-8000-00000000000a',
   'Near', 'Near St', array['0222222222'], ST_GeogFromText('SRID=4326;POINT(31.21 30.00)')),
  ('fc102000-0000-4000-8000-00000000000b', 'fc101000-0000-4000-8000-00000000000a',
   'Far', 'Far St', array['0222222223'], ST_GeogFromText('SRID=4326;POINT(31.30 30.00)'));
insert into riders (user_id, is_online, vendor_id) values
  ('fc100000-0000-4000-8000-000000000002', true, null),
  ('fc100000-0000-4000-8000-000000000003', true, null),
  ('fc100000-0000-4000-8000-000000000004', false, null),
  ('fc100000-0000-4000-8000-000000000005', true, 'fc101000-0000-4000-8000-00000000000a'),
  ('fc100000-0000-4000-8000-000000000008', true, null);
insert into rider_locations (rider_id, location) values
  ('fc100000-0000-4000-8000-000000000002', ST_GeogFromText('SRID=4326;POINT(31.20 30.00)'));

-- orders 1..10 (hex 1..a); each has one part with the same last digit, except
-- order 9 (parts 9 and a) and order a (parts b and c)
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable,
                    needs_confirmation_call)
  select ('fc103000-0000-4000-8000-0000000000' || lpad(to_hex(i), 2, '0'))::uuid,
         'fc100000-0000-4000-8000-000000000001', '12 Nile St', '01099999999',
         3000, 3125, 0, 6125, i = 3
    from generate_series(1, 10) i;
update orders set items_total = 10000 where id = 'fc103000-0000-4000-8000-000000000001';
update orders set items_total = 5000 where id = 'fc103000-0000-4000-8000-000000000002';
update orders set items_total = 7000 where id = 'fc103000-0000-4000-8000-000000000009';

-- p1 near+open, p2 far+open, p3 held, p4 own-riders, p5 pickup, p6 preparing,
-- p7 already B's, p8 cancelled, p9 and pa the two bags of one cart, pb open and
-- pc B's (one order, two riders: not claimable)
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                         fulfilment, status_code, items_total, vendor_discount,
                         promo_discount, rider_id, ready_at, commission_pct)
  select ('fc104000-0000-4000-8000-0000000000' || lpad(to_hex(n), 2, '0'))::uuid,
         ('fc103000-0000-4000-8000-0000000000' || lpad(to_hex(o), 2, '0'))::uuid,
         'fc101000-0000-4000-8000-00000000000a',
         case when far then 'fc102000-0000-4000-8000-00000000000b'
              else 'fc102000-0000-4000-8000-00000000000a' end::uuid,
         case when own then 'delivery_own_rider' else 'delivery_platform' end,
         case when own then 'own_riders' else 'platform_riders' end,
         case when pickup then 'pickup' else 'delivery' end,
         status, cash, 0, 0, rider, now(), 20
    from (values
      (1, 1, false, false, false, 'ready', 10000, null::uuid),
      (2, 2, true,  false, false, 'ready', 5000, null),
      (3, 3, false, false, false, 'ready', 3000, null),
      (4, 4, false, true,  false, 'ready', 3000, null),
      (5, 5, false, false, true,  'ready', 3000, null),
      (6, 6, false, false, false, 'preparing', 3000, null),
      (7, 7, false, false, false, 'ready', 3000, 'fc100000-0000-4000-8000-000000000003'),
      (8, 8, false, false, false, 'cancelled', 3000, null),
      (9, 9, false, false, false, 'ready', 4000, null),
      (10, 9, true, false, false, 'ready', 3000, null),
      (11, 10, false, false, false, 'ready', 3000, null),
      (12, 10, false, false, false, 'ready', 3000, 'fc100000-0000-4000-8000-000000000003')
    ) t(n, o, far, own, pickup, status, cash, rider);
insert into order_items (part_id, item_name, quantity, unit_price, line_total) values
  ('fc104000-0000-4000-8000-000000000001', '{"ar": "كشري", "en": "Koshari"}', 2, 5000, 10000);

select t_assert((select is_held from order_parts where id = 'fc104000-0000-4000-8000-000000000003'),
  'the held part really is held (0025 owns the flag)');

-- ===== rider A: the pool, nearest first, no customer in it =====
-- order 9 has no rider and two waiting bags, order a is partly B's, so the
-- claimable orders are 1, 2 and 9
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-000000000002"}', false);
create temp table pool_a as select rider_pool() as j;
select t_assert((select (j ->> 'online')::boolean from pool_a), 'an online rider reads the pool as online');
select t_assert((select jsonb_array_length(j -> 'orders') from pool_a) = 3,
  'three orders: not held, own-riders, pickup, preparing, taken, cancelled or partly held');
select t_assert((select j -> 'orders' -> 0 ->> 'order_id' from pool_a)
  = 'fc103000-0000-4000-8000-000000000001', 'the nearest order comes first');
select t_assert((select not exists (select 1 from pool_a, jsonb_array_elements(j -> 'orders') e
                                     where e ->> 'order_id' = 'fc103000-0000-4000-8000-00000000000a')),
  'an order with a bag already held by another rider is not in the pool');
select t_assert((select j -> 'orders' -> 0 ->> 'item_count' from pool_a) = '2'
            and (select j -> 'orders' -> 0 ->> 'cash_piasters' from pool_a) = '13125',
  'the card counts the items and carries the cash to collect: the bags plus the fee');
select t_assert((select j::text from pool_a) not like '%Pool Customer%'
            and (select j::text from pool_a) not like '%01099999999%'
            and (select j::text from pool_a) not like '%12 Nile St%',
  'a pool card carries no customer name, phone or address');

-- ===== RLS: waiting parts and own parts only, select only =====
create temp table seen_a as
  select count(*) filter (where id = 'fc104000-0000-4000-8000-000000000002') as open_visible,
         count(*) filter (where id = 'fc104000-0000-4000-8000-000000000007') as b_visible,
         count(*) filter (where id = 'fc104000-0000-4000-8000-000000000006') as preparing_visible
    from order_parts;
select t_assert((select open_visible from seen_a) = 1, 'a rider can select a waiting part');
select t_assert((select b_visible from seen_a) = 0, 'a rider cannot select another rider''s part');
select t_assert((select preparing_visible from seen_a) = 0,
  'and cannot select a part that is not waiting for a rider');
select t_assert(t_rows_0109($q$update order_parts set rider_id = 'fc100000-0000-4000-8000-000000000002'
                              where id = 'fc104000-0000-4000-8000-000000000002'$q$) = 0,
  'the pool policy is select only');

-- ===== rider B: no location row, so null distances =====
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-000000000003"}', false);
create temp table pool_b as select rider_pool() as j;
select t_assert((select count(*) from pool_b, jsonb_array_elements(j -> 'orders') e
                  where e ->> 'distance_m' is null) = 3,
  'a rider with no location row gets a null distance, never a made-up one');

-- ===== the claim, one order =====
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-000000000002"}', false);
create temp table claim_a as select rider_claim('fc103000-0000-4000-8000-000000000001') as j;
select t_assert((select jsonb_array_length(j -> 'parts') from claim_a) = 1
            and (select j -> 'parts' -> 0 ->> 'customer_phone' from claim_a) = '01099999999',
  'the claim answers the order''s cards, and only now do they carry the customer');
select t_assert((select rider_id from order_parts where id = 'fc104000-0000-4000-8000-000000000001')
  = 'fc100000-0000-4000-8000-000000000002', 'the part carries the claiming rider');
create temp table after_a as select rider_pool() as j;
select t_assert((select jsonb_array_length(j -> 'orders') from after_a) = 2,
  'the claimed order left the pool');
select t_assert((select (j ->> 'active_claims')::int from after_a) = 1
            and (select (j ->> 'max_active_claims')::int from after_a) = 1,
  'the payload tells the screen the rider is at the cap');
select t_assert(t_ms($q$select rider_claim('fc103000-0000-4000-8000-000000000001')$q$)
  = 'rider_order:already_taken', 'the second claim on the same order is refused');
select t_assert(t_ms($q$select rider_claim('fc100000-0000-4000-8000-00000000dead')$q$)
  = 'rider_order:already_taken', 'an unknown id answers the same');
select t_assert(t_ms($q$select rider_claim('fc103000-0000-4000-8000-00000000000a')$q$)
  = 'rider_order:already_taken', 'a partly held order is refused with already_taken');

-- ===== the cap: A holds one order, the default is one =====
select t_assert(t_ms($q$select rider_claim('fc103000-0000-4000-8000-000000000002')$q$)
  = 'rider_order:too_many_active', 'a rider holding one order is refused a second');
select t_assert((select rider_id from order_parts where id = 'fc104000-0000-4000-8000-000000000002') is null,
  'and the refused claim leaves the part open');
reset role;
update settings set value = '2'::jsonb where key = 'rider_max_active_claims';
set role authenticated;
select t_assert(t_act_0109($q$select rider_claim('fc103000-0000-4000-8000-000000000002')$q$) = 'ok',
  'with the cap raised to 2 in settings the same claim succeeds, no migration');
select t_assert((select rider_id from order_parts where id = 'fc104000-0000-4000-8000-000000000002')
  = 'fc100000-0000-4000-8000-000000000002', 'and the second order is A''s');
select t_assert((select (rider_pool() ->> 'active_claims')::int) = 2, 'the count follows the two orders');
reset role;
update settings set value = '1'::jsonb where key = 'rider_max_active_claims';
set role authenticated;
select t_assert(t_ms($q$select rider_claim('fc103000-0000-4000-8000-000000000001')$q$)
  = 'rider_order:already_taken', 'a held order answers already_taken, not too_many_active');

-- ===== two vendors, one card, one claim; a cap of one still lets both bags in =====
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-000000000008"}', false);
create temp table pool_e as select rider_pool() as j;
select t_assert((select jsonb_array_length(j -> 'orders') from pool_e) = 1
            and (select j -> 'orders' -> 0 ->> 'order_id' from pool_e) = 'fc103000-0000-4000-8000-000000000009',
  'the two-vendor order is one card');
select t_assert((select (j -> 'orders' -> 0 ->> 'part_count')::int from pool_e) = 2
            and (select jsonb_array_length(j -> 'orders' -> 0 -> 'vendors') from pool_e) = 2,
  'it names both bags and both vendors');
select t_assert((select (j -> 'orders' -> 0 ->> 'cash_piasters')::int from pool_e) = 10125
            and (select (j -> 'orders' -> 0 ->> 'delivery_fee_piasters')::int from pool_e) = 3125,
  'cash is both bags plus the order''s one fee, and the fee is named once');
select t_assert((select j -> 'orders' -> 0 ->> 'distance_m' from pool_e) is null,
  'E has no location, so no distance');
create temp table claim_e as select rider_claim('fc103000-0000-4000-8000-000000000009') as j;
select t_assert((select jsonb_array_length(j -> 'parts') from claim_e) = 2
            and (select count(*) from order_parts
                  where order_id = 'fc103000-0000-4000-8000-000000000009'
                    and rider_id = 'fc100000-0000-4000-8000-000000000008') = 2,
  'the claim takes both bags');
select t_assert((select (rider_pool() ->> 'active_claims')::int) = 1,
  'a two-vendor order is one claim, not two');

-- ===== the refusals, each its own code =====
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-000000000004"}', false);
select t_assert((select not (rider_pool() ->> 'online')::boolean)
            and (select jsonb_array_length(rider_pool() -> 'orders')) = 0,
  'an offline rider gets online=false and an empty pool');
select t_assert(t_ms($q$select rider_claim('fc103000-0000-4000-8000-000000000002')$q$)
  = 'rider_order:not_online', 'and cannot claim');
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-000000000005"}', false);
select t_assert(t_ms($q$select rider_pool()$q$) = 'rider_order:vendor_rider'
            and t_ms($q$select rider_claim('fc103000-0000-4000-8000-000000000002')$q$)
                = 'rider_order:vendor_rider',
  'a vendor-linked rider is told what is true');
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-000000000006"}', false);
select t_assert(t_ms($q$select rider_pool()$q$) = 'rider_order:not_a_rider'
            and t_ms($q$select rider_claim('fc103000-0000-4000-8000-000000000002')$q$)
                = 'rider_order:not_a_rider', 'a plain customer is not a rider');
select set_config('request.jwt.claims', '', false);
select t_assert(t_ms($q$select rider_pool()$q$) = 'rider_order:not_signed_in',
  'an anonymous session is refused first');

-- ===== admin_assign_rider still works, whatever it leaves on the order =====
-- Out of scope here by decision: it can put two riders on one order. Asserted
-- is only that it still assigns, and that what it assigns leaves the pool.
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-000000000007"}', false);
select t_assert(t_act_0109($q$select admin_assign_rider(
    'fc103000-0000-4000-8000-000000000002', 'fc100000-0000-4000-8000-000000000003')$q$) = 'ok',
  'admin_assign_rider still assigns by hand');
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-000000000003"}', false);
select t_assert((select rider_id from order_parts where id = 'fc104000-0000-4000-8000-000000000002')
  = 'fc100000-0000-4000-8000-000000000003', 'the part carries the admin''s rider');
select t_assert(t_ms($q$select rider_claim('fc103000-0000-4000-8000-000000000002')$q$)
  = 'rider_order:already_taken', 'and a claim on it is refused');

-- ===== what the claim left behind, read as the owner =====
reset role;
select t_assert((select count(*) from dispatch_offers
                  where part_id in ('fc104000-0000-4000-8000-000000000001',
                                    'fc104000-0000-4000-8000-000000000009',
                                    'fc104000-0000-4000-8000-00000000000a')
                    and answer = 'accepted') = 3,
  'one accepted dispatch_offers row per bag claimed, the shape admin_assign_rider leaves');
select t_assert((select count(*) from audit_log where action = 'rider_claim'
                    and row_id like 'fc104000%') >= 3, 'and an audit row per bag');
select t_assert((select count(*) from ledger_entries where order_id::text like 'fc103000%') = 0,
  'claiming moves no money');
select t_assert((select count(*) from order_events where part_id::text like 'fc104000%') = 0,
  'and writes no status event');

-- ===== the order's fee already written: the card promises food only =====
reset role;
-- (a) one bag delivered, one still waiting. A delivered part keeps its
--     rider_id, and the pool drops every order with a part that has one, so
--     this shape never reaches a rider's list. Asserted so a change to that
--     rule shows up here rather than on a rider's screen.
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable,
                    needs_confirmation_call)
  values
  ('fc103000-0000-4000-8000-00000000000b', 'fc100000-0000-4000-8000-000000000001',
   '12 Nile St', '01099999999', 8000, 3125, 0, 11125, false),
  ('fc103000-0000-4000-8000-00000000000c', 'fc100000-0000-4000-8000-000000000001',
   '12 Nile St', '01099999999', 8000, 3125, 0, 11125, false);
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                         fulfilment, status_code, items_total, vendor_discount,
                         promo_discount, rider_id, ready_at, commission_pct) values
  ('fc104000-0000-4000-8000-00000000000d', 'fc103000-0000-4000-8000-00000000000b',
   'fc101000-0000-4000-8000-00000000000a', 'fc102000-0000-4000-8000-00000000000b',
   'delivery_platform', 'platform_riders', 'delivery', 'delivered', 4000, 0, 0,
   'fc100000-0000-4000-8000-000000000003', now(), 20),
  ('fc104000-0000-4000-8000-00000000000e', 'fc103000-0000-4000-8000-00000000000b',
   'fc101000-0000-4000-8000-00000000000a', 'fc102000-0000-4000-8000-00000000000b',
   'delivery_platform', 'platform_riders', 'delivery', 'ready', 4000, 0, 0,
   null, now(), 20),
  -- (b) a refused bag and the order's refusal fee on the ledger, one bag still
  --     waiting: the shape that does reach the card with the fee already
  --     written. 0024 order_fee_ledgered reads exactly this row.
  ('fc104000-0000-4000-8000-00000000000f', 'fc103000-0000-4000-8000-00000000000c',
   'fc101000-0000-4000-8000-00000000000a', 'fc102000-0000-4000-8000-00000000000b',
   'delivery_platform', 'platform_riders', 'delivery', 'cancelled', 4000, 0, 0,
   null, now(), 20),
  ('fc104000-0000-4000-8000-000000000010', 'fc103000-0000-4000-8000-00000000000c',
   'fc101000-0000-4000-8000-00000000000a', 'fc102000-0000-4000-8000-00000000000b',
   'delivery_platform', 'platform_riders', 'delivery', 'ready', 4000, 0, 0,
   null, now(), 20);
insert into ledger_entries (account_type, account_id, order_id, part_id, entry_type, amount)
  values ('customer', 'fc100000-0000-4000-8000-000000000001',
          'fc103000-0000-4000-8000-00000000000c',
          'fc104000-0000-4000-8000-00000000000f', 'refusal_fee', 3125);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc100000-0000-4000-8000-000000000002"}', false);
select t_assert(not exists (
         select 1 from jsonb_array_elements(rider_pool() -> 'orders') e
          where e ->> 'order_id' = 'fc103000-0000-4000-8000-00000000000b'),
  'a delivered bag keeps its rider, so that order never reaches the pool');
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

rollback;
