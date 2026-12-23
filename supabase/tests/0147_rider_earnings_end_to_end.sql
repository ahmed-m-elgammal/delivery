-- 0147: the rider's money end to end, and the payload his earnings screen prints.
--
-- Three orders, driven the way the app drives them (place_order, the vendor's
-- steps, the rider's claim and steps), then one hand-in:
--
--   X  two vendors, one rider carries both bags and delivers them. The fee
--      rides with the first bag (0105), so the first delivery is cash + fee and
--      the earning, the second delivery is its own items only.
--   Y  the vendor rejects it, so no rider ever carries it and no rider money
--      is written.
--   Z  the admin cancels it, so the same.
--
-- The figures are the ones the earnings screen has to print, so this file is
-- the other half of app/test/rider_earnings_money_test.dart: the numbers below
-- are the numbers that test pins as text. Change one and change the other.
--
-- Runs as the authenticated role. Rolls back. Ids use the fe07 prefix.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- the arithmetic below depends on these, so set them rather than inherit them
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
  ('fe070000-0000-4000-8000-000000000001'), ('fe070000-0000-4000-8000-000000000002'),
  ('fe070000-0000-4000-8000-000000000003'), ('fe070000-0000-4000-8000-000000000004'),
  ('fe070000-0000-4000-8000-000000000005');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fe070000-0000-4000-8000-000000000001', 'google', true, 'Earnings Customer', '01070000001', 'e7-cust@test.example'),
  ('fe070000-0000-4000-8000-000000000002', 'google', true, 'Earnings Rider', '01070000002', 'e7-rider@test.example'),
  ('fe070000-0000-4000-8000-000000000003', 'google', true, 'Earnings Admin', '01070000003', 'e7-admin@test.example'),
  ('fe070000-0000-4000-8000-000000000004', 'google', true, 'Vendor A Staff', '01070000004', 'e7-a@test.example'),
  ('fe070000-0000-4000-8000-000000000005', 'google', true, 'Vendor B Staff', '01070000005', 'e7-b@test.example');
insert into user_roles (user_id, role, status) values
  ('fe070000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fe070000-0000-4000-8000-000000000003', 'admin', 'approved');
-- online, because a claim needs it (0121)
insert into riders (user_id, is_online) values ('fe070000-0000-4000-8000-000000000002', true);

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fe071000-0000-4000-8000-00000000000a', 'restaurant', 'e7-a', '{"ar": "أ", "en": "A"}', 'active', 'platform_riders'),
  ('fe071000-0000-4000-8000-00000000000b', 'restaurant', 'e7-b', '{"ar": "ب", "en": "B"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min) values
  ('fe072000-0000-4000-8000-00000000000a', 'fe071000-0000-4000-8000-00000000000a',
   'Main', 'Branch A St', array['0222222222'], 10),
  ('fe072000-0000-4000-8000-00000000000b', 'fe071000-0000-4000-8000-00000000000b',
   'Main', 'Branch B St', array['0222222223'], 10);
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b
   cross join generate_series(0, 6) w
   where b.id in ('fe072000-0000-4000-8000-00000000000a', 'fe072000-0000-4000-8000-00000000000b');
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fe071000-0000-4000-8000-00000000000a', 'fe070000-0000-4000-8000-000000000004', 'owner'),
  ('fe071000-0000-4000-8000-00000000000b', 'fe070000-0000-4000-8000-000000000005', 'owner');

insert into items (id, vendor_id, name) values
  ('fe073000-0000-4000-8000-00000000000a', 'fe071000-0000-4000-8000-00000000000a', '{"ar": "كشري", "en": "Koshari"}'),
  ('fe073000-0000-4000-8000-00000000000b', 'fe071000-0000-4000-8000-00000000000b', '{"ar": "بيتزا", "en": "Pizza"}');
insert into item_variants (id, item_id, label, price) values
  ('fe074000-0000-4000-8000-00000000000a', 'fe073000-0000-4000-8000-00000000000a', '{"en": "Large"}', 10000),
  ('fe074000-0000-4000-8000-00000000000b', 'fe073000-0000-4000-8000-00000000000b', '{"en": "Large"}', 5000);

insert into addresses (id, user_id, line, phone, location) values
  ('fe075000-0000-4000-8000-000000000001', 'fe070000-0000-4000-8000-000000000001',
   '12 Nile St', '01070000001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));

-- ===== the customer places three orders =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe070000-0000-4000-8000-000000000001"}', false);

-- X: koshari x2 from A (20000) and pizza x1 from B (5000)
drop table if exists o_x; create temp table o_x (id uuid);
grant all on o_x to authenticated;
insert into o_x select place_order('fe075000-0000-4000-8000-000000000001',
  '[{"variant_id": "fe074000-0000-4000-8000-00000000000a", "quantity": 2},
    {"variant_id": "fe074000-0000-4000-8000-00000000000b", "quantity": 1}]'::jsonb);
-- Y: pizza x1 from B only
drop table if exists o_y; create temp table o_y (id uuid);
grant all on o_y to authenticated;
insert into o_y select place_order('fe075000-0000-4000-8000-000000000001',
  '[{"variant_id": "fe074000-0000-4000-8000-00000000000b", "quantity": 1}]'::jsonb);
-- Z: koshari x1 from A only, cancelled before anybody carries it
drop table if exists o_z; create temp table o_z (id uuid);
grant all on o_z to authenticated;
insert into o_z select place_order('fe075000-0000-4000-8000-000000000001',
  '[{"variant_id": "fe074000-0000-4000-8000-00000000000a", "quantity": 1}]'::jsonb);

-- the fee the arithmetic below uses: base 2500 + 25% for the second vendor
select t_assert((select delivery_fee_total from orders where id = (select id from o_x)) = 3125,
  'two vendors: base 2500 plus 25 percent is 3125');
select t_assert((select items_total from orders where id = (select id from o_x)) = 25000,
  'the items are the server''s prices, 2 x 10000 and 1 x 5000');

-- ===== X: the vendors cook, the rider carries both bags =====
select set_config('request.jwt.claims', '{"sub":"fe070000-0000-4000-8000-000000000004"}', false);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o_x)
  and p.vendor_id = 'fe071000-0000-4000-8000-00000000000a'), 'accept', 10);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o_x)
  and p.vendor_id = 'fe071000-0000-4000-8000-00000000000a'), 'ready');
select set_config('request.jwt.claims', '{"sub":"fe070000-0000-4000-8000-000000000005"}', false);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o_x)
  and p.vendor_id = 'fe071000-0000-4000-8000-00000000000b'), 'accept', 10);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o_x)
  and p.vendor_id = 'fe071000-0000-4000-8000-00000000000b'), 'ready');

select set_config('request.jwt.claims', '{"sub":"fe070000-0000-4000-8000-000000000002"}', false);
drop table if exists claim_x; create temp table claim_x as select rider_claim((select id from o_x)) as j;
grant all on claim_x to authenticated;
select t_assert((select jsonb_array_length(j -> 'parts') from claim_x) = 2,
  'one claim takes both bags of the order');
select t_assert((select count(*) from order_parts where order_id = (select id from o_x)
  and rider_id = 'fe070000-0000-4000-8000-000000000002') = 2, 'both bags are his');

-- the A bag first: its delivery carries the fee and the earning
drop table if exists pa; create temp table pa (id uuid);
grant all on pa to authenticated;
insert into pa select p.id from order_parts p where p.order_id = (select id from o_x)
  and p.vendor_id = 'fe071000-0000-4000-8000-00000000000a';
select rider_order_action((select id from pa), 'picked_up');
select rider_order_action((select id from pa), 'on_the_way');
select rider_order_action((select id from pa), 'delivered');
-- then the B bag: its own items only, no second fee and no second earning
drop table if exists pb; create temp table pb (id uuid);
grant all on pb to authenticated;
insert into pb select p.id from order_parts p where p.order_id = (select id from o_x)
  and p.vendor_id = 'fe071000-0000-4000-8000-00000000000b';
select rider_order_action((select id from pb), 'picked_up');
select rider_order_action((select id from pb), 'on_the_way');
select rider_order_action((select id from pb), 'delivered');
reset role;

-- what the ledger records for order X, row by row
select t_assert((select amount from ledger_entries where part_id = (select id from pa)
  and entry_type = 'cash_collected') = 23125,
  'the first bag carries its 20000 plus the 3125 fee');
select t_assert((select amount from ledger_entries where part_id = (select id from pa)
  and entry_type = 'rider_earning') = -2500,
  'the earning is the fee minus 20 percent commission, written negative');
select t_assert((select amount from ledger_entries where part_id = (select id from pb)
  and entry_type = 'cash_collected') = 5000,
  'the second bag carries its own items and no fee');
select t_assert(not exists (select 1 from ledger_entries where part_id = (select id from pb)
  and entry_type = 'rider_earning'), 'the second bag earns nothing: the fee was already split');
select t_assert((select count(*) from ledger_entries where order_id = (select id from o_x)
  and entry_type = 'platform_fee') = 1, 'the commission is written once per order');
select t_assert(money_balance('rider', 'fe070000-0000-4000-8000-000000000002') = 25625,
  'he holds 23125 + 5000 of cash and is owed 2500: 25625');

-- ===== Y: the vendor rejects it, nobody carries it, no rider money =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe070000-0000-4000-8000-000000000005"}', false);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o_y)), 'reject');
reset role;
select t_assert((select status_code from order_parts where order_id = (select id from o_y)) = 'rejected',
  'the rejected part is terminal');
select t_assert(not exists (select 1 from ledger_entries le join order_parts p on p.id = le.part_id
  where p.order_id = (select id from o_y) and le.account_type = 'rider'),
  'a rejected part writes no rider money');

-- ===== Z: the admin cancels it before a rider touches it =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe070000-0000-4000-8000-000000000003"}', false);
select admin_cancel_order((select id from o_z), 'customer changed their mind');
reset role;
select t_assert((select status_code from order_parts where order_id = (select id from o_z)) = 'cancelled',
  'the cancelled part is terminal');
select t_assert(not exists (select 1 from ledger_entries le join order_parts p on p.id = le.part_id
  where p.order_id = (select id from o_z) and le.account_type = 'rider'),
  'a cancelled order writes no rider money');

-- ===== the rider's own statement: what the earnings screen renders =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe070000-0000-4000-8000-000000000002"}', false);
drop table if exists st; create temp table st as select rider_statement() as j;
grant all on st to authenticated;
select t_assert((select (j ->> 'balance')::bigint from st) = 25625, 'balance: he owes 25625 piasters');
select t_assert((select (j ->> 'collected')::bigint from st) = 28125, 'collected: 23125 + 5000');
select t_assert((select (j ->> 'earned')::bigint from st) = 2500, 'earned: 2500, positive');
select t_assert((select (j ->> 'handed_in')::bigint from st) = 0, 'nothing handed in yet');
select t_assert((select (j ->> 'paid_out')::bigint from st) = 0, 'nothing paid out yet');
select t_assert((select jsonb_array_length(j -> 'rows') from st) = 3, 'three rows: two cash, one earning');
select t_assert((select array_agg(r ->> 'entry_type' order by (r ->> 'id')::bigint desc)
                   from st, jsonb_array_elements(j -> 'rows') r)
                 = array['cash_collected', 'rider_earning', 'cash_collected'],
  'newest first: the B bag''s cash, then the earning, then the A bag''s cash and fee');

select t_assert((select array_agg((r ->> 'amount')::bigint order by (r ->> 'id')::bigint desc)
                   from st, jsonb_array_elements(j -> 'rows') r)
                 = array[5000, -2500, 23125]::bigint[],
  'the three amounts the screen prints, newest first: 50, 25 and 128.25');

-- ===== he hands in the net, which is what the ledger allows =====
-- admin_settle refuses more than the balance (money_fail('exceeds_balance')),
-- so a rider hands in what he owes: the cash he took, less the cut he keeps.
select set_config('request.jwt.claims', '{"sub":"fe070000-0000-4000-8000-000000000003"}', false);
select t_assert(t_ms($q$select admin_settle('rider', 'fe070000-0000-4000-8000-000000000002', 25625)$q$) = 'ok',
  'the admin records the 25625 he hands over');
select t_assert(t_ms($q$select admin_settle('rider', 'fe070000-0000-4000-8000-000000000002', 1)$q$)
  = 'admin_money:exceeds_balance', 'and the database will not take a piaster more than he owes');
select set_config('request.jwt.claims', '{"sub":"fe070000-0000-4000-8000-000000000002"}', false);
drop table if exists st2; create temp table st2 as select rider_statement() as j;
grant all on st2 to authenticated;
select t_assert((select (j ->> 'balance')::bigint from st2) = 0, 'the account is square after the hand-in');
select t_assert((select (j ->> 'handed_in')::bigint from st2) = 25625, 'handed_in is 25625, positive');
select t_assert((select (j ->> 'earned')::bigint from st2) = 2500, 'the earning is untouched by a hand-in');
select t_assert((select jsonb_array_length(j -> 'rows') from st2) = 4, 'the hand-in is a fourth row');

-- ===== a credit with no cash against it: the company owes him =====
-- The state 0103 covers, reached the way 0103 reaches it: an earning entry on
-- his account with nothing collected against it. A rider with 2500 owed has to
-- see that the company owes him, not a minus sign on a figure he owes.
reset role;
insert into ledger_entries (account_type, account_id, entry_type, amount, note, created_by) values
  ('rider', 'fe070000-0000-4000-8000-000000000002', 'rider_earning', -2500,
   'a delivery credited after the hand-in', 'fe070000-0000-4000-8000-000000000003');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe070000-0000-4000-8000-000000000002"}', false);
drop table if exists st3; create temp table st3 as select rider_statement() as j;
grant all on st3 to authenticated;
select t_assert((select (j ->> 'balance')::bigint from st3) = -2500,
  'a credit with no cash against it leaves the company owing him 2500');
select t_assert((select (j ->> 'earned')::bigint from st3) = 5000, 'and both credits count as earned');

-- ===== the payout closes it =====
select set_config('request.jwt.claims', '{"sub":"fe070000-0000-4000-8000-000000000003"}', false);
select t_assert(t_ms($q$select admin_payout('fe070000-0000-4000-8000-000000000002', 2500, 'cash')$q$) = 'ok',
  'the admin pays out the 2500 the company owes him');
select set_config('request.jwt.claims', '{"sub":"fe070000-0000-4000-8000-000000000002"}', false);
drop table if exists st4; create temp table st4 as select rider_statement() as j;
grant all on st4 to authenticated;
select t_assert((select (j ->> 'balance')::bigint from st4) = 0, 'the account is square after the payout');
select t_assert((select (j ->> 'paid_out')::bigint from st4) = 2500, 'paid_out is 2500, positive');
select t_assert((select (j ->> 'handed_in')::bigint from st4) = 25625, 'and the hand-in still stands on its own');
select t_assert((select array_agg(r ->> 'entry_type' order by (r ->> 'id')::bigint desc)
                   from st4, jsonb_array_elements(j -> 'rows') r)
                 = array['settlement', 'rider_earning', 'settlement',
                         'cash_collected', 'rider_earning', 'cash_collected'],
  'six rows, newest first: the payout, the credit, the hand-in, then the deliveries');
reset role;

-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '25'::jsonb where key = 'commission_pct';
update settings set value = '3'::jsonb where key = 'max_vendors_per_cart';
rollback;
