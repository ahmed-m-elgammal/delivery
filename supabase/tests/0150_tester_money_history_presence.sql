-- 0150: the tester's own pass over the three tabs, against the real functions.
--
-- One split order (two vendors, one rider carrying both bags) and nothing else,
-- so every figure below is this order's and can be checked by hand:
--
--   items 2 x 8000 (A) + 1 x 6000 (B) = 22000
--   fee   2500 base + 25 percent for the second vendor = 3125
--   commission 20 percent of the fee = 625, so the earning is 2500
--   cash  A bag 16000 + 3125 = 19125, B bag 6000, collected 25125
--
-- Driven the way the app drives it: place_order, the vendors' steps, the
-- rider's claim and steps, the admin's settle and payout. Rolls back. Ids use
-- the ff08 prefix so nothing here can collide with another file's fixture.
--
-- What it pins, in order:
--   1. a page holding only one of the order's rows still carries the order's
--      collected, earned and net, because the server sums the order (0147)
--   2. the order's third row, on the next page, carries the same three figures
--   3. the balance is the orders' nets plus the rows that are not orders, with
--      a hand-in, a credit and a payout in the same ledger
--   4. history has no line while a bag is still with him, and exactly one line
--      per order once every part he carries is terminal (0148)
--   5. one order carries one time on both tabs
--   6. going offline with an active part is refused, and allowed once he is
--      clear (0090)
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '25' where key = 'extra_vendor_fee_pct';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = 'true' where key = 'multi_vendor_cart_enabled';
update settings set value = '2' where key = 'max_vendors_per_cart';
update settings set value = '20' where key = 'commission_pct';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '1' where key = 'rider_max_active_claims';

-- customer 01, rider 02, admin 03, vendor A staff 04, vendor B staff 05
insert into auth.users (id) values
  ('ff080000-0000-4000-8000-000000000001'), ('ff080000-0000-4000-8000-000000000002'),
  ('ff080000-0000-4000-8000-000000000003'), ('ff080000-0000-4000-8000-000000000004'),
  ('ff080000-0000-4000-8000-000000000005');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('ff080000-0000-4000-8000-000000000001', 'google', true, 'Tester Customer', '01080000001', 't8-cust@test.example'),
  ('ff080000-0000-4000-8000-000000000002', 'google', true, 'Tester Rider', '01080000002', 't8-rider@test.example'),
  ('ff080000-0000-4000-8000-000000000003', 'google', true, 'Tester Admin', '01080000003', 't8-admin@test.example'),
  ('ff080000-0000-4000-8000-000000000004', 'google', true, 'Vendor A Staff', '01080000004', 't8-a@test.example'),
  ('ff080000-0000-4000-8000-000000000005', 'google', true, 'Vendor B Staff', '01080000005', 't8-b@test.example');
insert into user_roles (user_id, role, status) values
  ('ff080000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('ff080000-0000-4000-8000-000000000003', 'admin', 'approved');
insert into riders (user_id, is_online) values ('ff080000-0000-4000-8000-000000000002', true);

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('ff081000-0000-4000-8000-00000000000a', 'restaurant', 't15-a', '{"ar": "أ", "en": "A"}', 'active', 'platform_riders'),
  ('ff081000-0000-4000-8000-00000000000b', 'restaurant', 't15-b', '{"ar": "ب", "en": "B"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min) values
  ('ff082000-0000-4000-8000-00000000000a', 'ff081000-0000-4000-8000-00000000000a', 'Main', 'A St', array['0222222222'], 10),
  ('ff082000-0000-4000-8000-00000000000b', 'ff081000-0000-4000-8000-00000000000b', 'Main', 'B St', array['0222222223'], 10);
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b cross join generate_series(0, 6) w
   where b.id in ('ff082000-0000-4000-8000-00000000000a', 'ff082000-0000-4000-8000-00000000000b');
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('ff081000-0000-4000-8000-00000000000a', 'ff080000-0000-4000-8000-000000000004', 'owner'),
  ('ff081000-0000-4000-8000-00000000000b', 'ff080000-0000-4000-8000-000000000005', 'owner');
insert into items (id, vendor_id, name) values
  ('ff083000-0000-4000-8000-00000000000a', 'ff081000-0000-4000-8000-00000000000a', '{"ar": "كشري", "en": "Koshari"}'),
  ('ff083000-0000-4000-8000-00000000000b', 'ff081000-0000-4000-8000-00000000000b', '{"ar": "بيتزا", "en": "Pizza"}');
insert into item_variants (id, item_id, label, price) values
  ('ff084000-0000-4000-8000-00000000000a', 'ff083000-0000-4000-8000-00000000000a', '{"en": "Large"}', 8000),
  ('ff084000-0000-4000-8000-00000000000b', 'ff083000-0000-4000-8000-00000000000b', '{"en": "Large"}', 6000);
insert into addresses (id, user_id, line, phone, location) values
  ('ff085000-0000-4000-8000-000000000001', 'ff080000-0000-4000-8000-000000000001',
   '9 Tester St', '01080000001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"ff080000-0000-4000-8000-000000000001"}', false);
drop table if exists o_p; create temp table o_p (id uuid);
grant all on o_p to authenticated;
insert into o_p select place_order('ff085000-0000-4000-8000-000000000001',
  '[{"variant_id": "ff084000-0000-4000-8000-00000000000a", "quantity": 2},
    {"variant_id": "ff084000-0000-4000-8000-00000000000b", "quantity": 1}]'::jsonb);

select t_assert((select items_total from orders where id = (select id from o_p)) = 22000,
  'items are the server prices: 2 x 8000 and 1 x 6000');
select t_assert((select delivery_fee_total from orders where id = (select id from o_p)) = 3125,
  'two vendors: 2500 base plus 25 percent is 3125');

-- both vendors cook
select set_config('request.jwt.claims', '{"sub":"ff080000-0000-4000-8000-000000000004"}', false);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o_p)
  and p.vendor_id = 'ff081000-0000-4000-8000-00000000000a'), 'accept', 10);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o_p)
  and p.vendor_id = 'ff081000-0000-4000-8000-00000000000a'), 'ready');
select set_config('request.jwt.claims', '{"sub":"ff080000-0000-4000-8000-000000000005"}', false);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o_p)
  and p.vendor_id = 'ff081000-0000-4000-8000-00000000000b'), 'accept', 10);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o_p)
  and p.vendor_id = 'ff081000-0000-4000-8000-00000000000b'), 'ready');

-- the rider takes both bags and delivers the A one
select set_config('request.jwt.claims', '{"sub":"ff080000-0000-4000-8000-000000000002"}', false);
drop table if exists claim_p; create temp table claim_p as select rider_claim((select id from o_p)) as j;
grant all on claim_p to authenticated;
select t_assert((select jsonb_array_length(j -> 'parts') from claim_p) = 2, 'one claim takes both bags');
drop table if exists pa; create temp table pa (id uuid);
grant all on pa to authenticated;
insert into pa select p.id from order_parts p where p.order_id = (select id from o_p)
  and p.vendor_id = 'ff081000-0000-4000-8000-00000000000a';
drop table if exists pb; create temp table pb (id uuid);
grant all on pb to authenticated;
insert into pb select p.id from order_parts p where p.order_id = (select id from o_p)
  and p.vendor_id = 'ff081000-0000-4000-8000-00000000000b';
select rider_order_action((select id from pa), 'picked_up');
select rider_order_action((select id from pa), 'on_the_way');
select rider_order_action((select id from pa), 'delivered');
select rider_order_action((select id from pb), 'picked_up');

-- ===== 1. one bag delivered, one still with him =====
drop table if exists st1; create temp table st1 as select rider_statement(1) as j;
grant all on st1 to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from st1) = 1,
  'the page holds one row, and the order has two');
select t_assert((select (r ->> 'collected')::bigint from st1, jsonb_array_elements(j -> 'rows') r) = 19125,
  'that one row carries the order collected: 16000 plus the 3125 fee');
select t_assert((select (r ->> 'earned')::bigint from st1, jsonb_array_elements(j -> 'rows') r) = 2500,
  'and the order earned: the fee less 20 percent');
select t_assert((select (r ->> 'net')::bigint from st1, jsonb_array_elements(j -> 'rows') r) = 16625,
  'and the order net so far: 19125 less 2500');

-- ===== 4. history has no line while a bag is still with him =====
drop table if exists h1; create temp table h1 as select rider_order_history(20) as j;
grant all on h1 to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from h1) = 0,
  'a bag is still with him, so the order is not history yet');

-- ===== 6. going offline with an active part is refused =====
select t_assert(t_ms($q$select set_rider_online(false)$q$) = 'rider:active_part',
  'the server refuses going offline while he carries a bag');
select t_assert((select (j ->> 'is_online')::boolean from (select rider_statement(1) as j) s),
  'and he is still online, because a refused write changes nothing');

-- ===== the second bag lands =====
select rider_order_action((select id from pb), 'on_the_way');
select rider_order_action((select id from pb), 'delivered');

-- The ledger writes the earning minutes after the delivery in the real world.
-- Shift this order's ledger rows so the two times cannot be the same number:
-- without it, "dated by the delivery" and "dated by the ledger row" would both
-- pass, because one fixture transaction stamps every row with one timestamp.
reset role;
-- ledger_entries is append-only (its trigger refuses UPDATE), and a fixture
-- inside one transaction stamps every row with one timestamp. Turn the triggers
-- off for this one update so the fixture looks like the real world, where the
-- earning lands minutes after the delivery, and turn them back on at once.
set session_replication_role = replica;
update ledger_entries set created_at = created_at + interval '9 minutes'
 where account_type = 'rider' and account_id = 'ff080000-0000-4000-8000-000000000002'
   and order_id = (select id from o_p);
set session_replication_role = origin;
select t_assert(t_ms($q$update ledger_entries set note = 'x' where account_id = 'ff080000-0000-4000-8000-000000000002'$q$)
  like 'append-only%', 'and the append-only rule is back on: the fixture left no hole');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"ff080000-0000-4000-8000-000000000002"}', false);

-- ===== 2. the order's rows, and the page boundary =====
drop table if exists p1; create temp table p1 as select rider_statement(2) as j;
grant all on p1 to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from p1) = 2, 'page one holds two of the three rows');
select t_assert((select count(distinct (r ->> 'collected')::bigint) from p1, jsonb_array_elements(j -> 'rows') r) = 1
  and (select (r ->> 'collected')::bigint from p1, jsonb_array_elements(j -> 'rows') r limit 1) = 25125,
  'both rows carry the order collected 25125: 19125 plus 6000');
select t_assert((select (r ->> 'net')::bigint from p1, jsonb_array_elements(j -> 'rows') r limit 1) = 22625,
  'and the order net 22625: 25125 less the 2500 earned');
drop table if exists st2b; create temp table st2b as select rider_statement(2, ((select j from p1) -> 'rows' -> -1 ->> 'id')::bigint) as j;
grant all on st2b to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from st2b) = 1,
  'page two holds the order third row on its own');
select t_assert((select (r ->> 'collected')::bigint from st2b, jsonb_array_elements(j -> 'rows') r) = 25125
  and (select (r ->> 'earned')::bigint from st2b, jsonb_array_elements(j -> 'rows') r) = 2500
  and (select (r ->> 'net')::bigint from st2b, jsonb_array_elements(j -> 'rows') r) = 22625,
  'and it carries the same three figures as page one, not its own row amount');

-- ===== 4 and 5. history: one line per order, and the same time as the money tab =====
drop table if exists h2; create temp table h2 as select rider_order_history(20) as j;
grant all on h2 to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from h2) = 1, 'both bags terminal: one line for the order');
select t_assert((select r ->> 'status_code' from h2, jsonb_array_elements(j -> 'rows') r) = 'delivered',
  'and it ended delivered');
select t_assert((select r ->> 'order_code' from h2, jsonb_array_elements(j -> 'rows') r)
  = (select r ->> 'order_code' from p1, jsonb_array_elements(j -> 'rows') r limit 1),
  'the history line names the same order as the money line');
select t_assert((select (r ->> 'at')::timestamptz from h2, jsonb_array_elements(j -> 'rows') r)
  = (select (r ->> 'ended_at')::timestamptz from p1, jsonb_array_elements(j -> 'rows') r limit 1),
  'one order, one time: history at equals the money line ended_at');
select t_assert((select count(distinct (r ->> 'ended_at')) from p1, jsonb_array_elements(j -> 'rows') r) = 1,
  'and every row of the order is dated by the same moment');
select t_assert((select (r ->> 'ended_at')::timestamptz
                   from p1, jsonb_array_elements(j -> 'rows') r limit 1)
                 = (select ev.at from order_events ev
                     where ev.part_id = (select id from pb) and ev.status_code = 'delivered'),
  'that moment is the second bag''s delivery event, not the ledger row');
select t_assert((select (r ->> 'ended_at')::timestamptz <> (r ->> 'created_at')::timestamptz
                   from p1, jsonb_array_elements(j -> 'rows') r limit 1),
  'and the two are nine minutes apart here, so the assertion above tells them apart');

-- ===== 6. clear of the market, the write goes through =====
select t_assert((select set_rider_online(false)) = false, 'with every part terminal he can go offline');
select t_assert((select (j ->> 'is_online')::boolean from (select rider_statement(1) as j) s) = false,
  'and the statement reports him offline');
-- a period to be online in: 0188 refuses the flag with no open shift, and this
-- fixture is about the money, not the shift, so he gets a plain open period
reset role;
insert into shifts (rider_id, started_at)
  values ('ff080000-0000-4000-8000-000000000002', now() - interval '4 hours');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"ff080000-0000-4000-8000-000000000002"}', false);
select set_rider_online(true);

-- ===== 3. the balance, with a hand-in, a credit and a payout in one ledger =====
reset role;
select set_config('request.jwt.claims', '{"sub":"ff080000-0000-4000-8000-000000000003"}', false);
set role authenticated;
select t_assert(t_ms($q$select admin_settle('rider', 'ff080000-0000-4000-8000-000000000002', 22625)$q$) = 'ok',
  'he hands in the 22625 he owes');
select t_assert(t_ms($q$select admin_settle('rider', 'ff080000-0000-4000-8000-000000000002', 1)$q$)
  = 'admin_money:exceeds_balance', 'and not a piaster more than he owes');
reset role;
insert into ledger_entries (account_type, account_id, entry_type, amount, note, created_by) values
  ('rider', 'ff080000-0000-4000-8000-000000000002', 'rider_earning', -2500,
   'a delivery credited after the hand-in', 'ff080000-0000-4000-8000-000000000003');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"ff080000-0000-4000-8000-000000000003"}', false);
select t_assert(t_ms($q$select admin_payout('ff080000-0000-4000-8000-000000000002', 2500, 'cash')$q$) = 'ok',
  'the company pays him the 2500 it owes');

select set_config('request.jwt.claims', '{"sub":"ff080000-0000-4000-8000-000000000002"}', false);
drop table if exists st4; create temp table st4 as select rider_statement(20) as j;
grant all on st4 to authenticated;
select t_assert((select (j ->> 'balance')::bigint from st4) = 0, 'square after the payout');
select t_assert((select (j ->> 'collected')::bigint from st4) = 25125
  and (select (j ->> 'earned')::bigint from st4) = 5000
  and (select (j ->> 'handed_in')::bigint from st4) = 22625
  and (select (j ->> 'paid_out')::bigint from st4) = 2500,
  'the four all-time figures: 25125, 5000, 22625, 2500');
select t_assert((select (j ->> 'collected')::bigint - (j ->> 'earned')::bigint
                       - (j ->> 'handed_in')::bigint + (j ->> 'paid_out')::bigint from st4) = 0,
  'balance = collected - earned - handed_in + paid_out');
select t_assert(
  (select coalesce(sum(net), 0) from (
     select sum(amount) filter (where entry_type <> 'settlement') as net
       from ledger_entries
      where account_type = 'rider' and account_id = 'ff080000-0000-4000-8000-000000000002'
        and order_id is not null
      group by order_id) o)
  + (select coalesce(sum(amount), 0) from ledger_entries
      where account_type = 'rider' and account_id = 'ff080000-0000-4000-8000-000000000002'
        and order_id is null)
  = (select (j ->> 'balance')::bigint from st4),
  'balance = every order net plus every row that is not an order');
select t_assert((select count(*) from st4, jsonb_array_elements(j -> 'rows') r
                  where r ->> 'order_code' is not null and (r ->> 'net')::bigint <> 0) = 3,
  'the order still shows its three rows, each with the order net');
select t_assert((select count(*) from st4, jsonb_array_elements(j -> 'rows') r
                  where r ->> 'order_code' is null) = 3,
  'and the hand-in, the credit and the payout are three rows with no order');
select t_assert((select count(*) from st4, jsonb_array_elements(j -> 'rows') r
                  where r ->> 'order_code' is null and r ->> 'ended_at' is not null) = 0,
  'a row that is not an order is dated by its own created_at, not an order end');

select 'PAYLOAD st1 ' || (select j from st1)::text;
select 'PAYLOAD st2a ' || (select j from p1)::text;
select 'PAYLOAD st2b ' || (select j from st2b)::text;
select 'PAYLOAD st4 ' || (select j from st4)::text;
select 'PAYLOAD h1 ' || (select j from h1)::text;
select 'PAYLOAD h2 ' || (select j from h2)::text;
-- ===== 8. an order whose later terminal event carries the higher id =====
-- order_events.id is a bigserial, so the event written last has the highest id
-- whatever time it carries. This order is a split one: the A bag is delivered,
-- then the B bag, and the B bag's delivery is then moved an hour back with the
-- append-only trigger off for that one statement. The highest id is now the
-- earlier time, which is the shape a clock skew or a retried write leaves
-- behind. Both tabs must date the order by the later event, the moment he
-- actually finished it, and not by the higher id.
select set_config('request.jwt.claims', '{"sub":"ff080000-0000-4000-8000-000000000001"}', false);
drop table if exists o_q; create temp table o_q (id uuid);
grant all on o_q to authenticated;
insert into o_q select place_order('ff085000-0000-4000-8000-000000000001',
  '[{"variant_id": "ff084000-0000-4000-8000-00000000000a", "quantity": 1},
    {"variant_id": "ff084000-0000-4000-8000-00000000000b", "quantity": 1}]'::jsonb);
select set_config('request.jwt.claims', '{"sub":"ff080000-0000-4000-8000-000000000004"}', false);
drop table if exists pq_a; create temp table pq_a (id uuid);
grant all on pq_a to authenticated;
insert into pq_a select p.id from order_parts p where p.order_id = (select id from o_q)
  and p.vendor_id = 'ff081000-0000-4000-8000-00000000000a';
select vendor_order_action((select id from pq_a), 'accept', 10);
select vendor_order_action((select id from pq_a), 'ready');
select set_config('request.jwt.claims', '{"sub":"ff080000-0000-4000-8000-000000000005"}', false);
drop table if exists pq_b; create temp table pq_b (id uuid);
grant all on pq_b to authenticated;
insert into pq_b select p.id from order_parts p where p.order_id = (select id from o_q)
  and p.vendor_id = 'ff081000-0000-4000-8000-00000000000b';
select vendor_order_action((select id from pq_b), 'accept', 10);
select vendor_order_action((select id from pq_b), 'ready');
select set_config('request.jwt.claims', '{"sub":"ff080000-0000-4000-8000-000000000002"}', false);
select rider_claim((select id from o_q));
select rider_order_action((select id from pq_a), 'picked_up');
select rider_order_action((select id from pq_a), 'on_the_way');
select rider_order_action((select id from pq_a), 'delivered');
select rider_order_action((select id from pq_b), 'picked_up');
select rider_order_action((select id from pq_b), 'on_the_way');
select rider_order_action((select id from pq_b), 'delivered');
drop table if exists q_end; create temp table q_end as select ev.at as at from order_events ev
  where ev.part_id = (select id from pq_a) and ev.status_code = 'delivered';
grant all on q_end to authenticated;
reset role;
set session_replication_role = replica;
update order_events set at = at - interval '1 hour'
 where part_id = (select id from pq_b) and status_code = 'delivered';
set session_replication_role = origin;
drop table if exists q_code; create temp table q_code as select order_code((select id from o_q)) as code;
grant all on q_code to authenticated;
select t_assert(t_ms($q$update order_events set note = 'x' where part_id = (select id from pq_a)$q$)
  like 'append-only%', 'and the append-only rule is back on here too');
select t_assert((select max(id) from order_events where part_id = (select id from pq_b))
  > (select max(id) from order_events where part_id = (select id from pq_a))
  and (select at from order_events where part_id = (select id from pq_b) and status_code = 'delivered')
      < (select at from q_end),
  'the fixture is the shape it claims: the higher id carries the earlier time');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"ff080000-0000-4000-8000-000000000002"}', false);
drop table if exists q_hist; create temp table q_hist as select rider_order_history(50) as j;
grant all on q_hist to authenticated;
drop table if exists q_money; create temp table q_money as select rider_statement(50) as j;
grant all on q_money to authenticated;
select t_assert((select (r ->> 'at')::timestamptz from q_hist, jsonb_array_elements(j -> 'rows') r
                  where r ->> 'order_code' = (select code from q_code))
                 = (select at from q_end),
  'history dates the order by the later event, not by the higher id');
select t_assert((select (r ->> 'ended_at')::timestamptz from q_money, jsonb_array_elements(j -> 'rows') r
                  where r ->> 'order_code' = (select code from q_code) limit 1)
                 = (select at from q_end),
  'and the money line carries that same later time');

reset role;
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '25'::jsonb where key = 'commission_pct';
update settings set value = '3'::jsonb where key = 'max_vendors_per_cart';
rollback;
