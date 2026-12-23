-- 106: rider_statement's page carries each order's three figures (0147).
--
-- One two-vendor order, carried by one rider and delivered bag by bag, so the
-- ledger writes two cash rows and one earning row on the same order (0105 puts
-- the fee, and so the earning, on the part delivered first). Then he hands in
-- what he owes and the company pays out a credit, which are the two rows on his
-- account that are not orders at all.
--
-- What this file has to prove, because the Done screen prints these figures as
-- one line per order and the row must never disagree with the header above it:
--   1. every row of the order carries the same three figures, and they are the
--      order's, not the row's: collected 28125, earned 2500, net 25625;
--   2. a page that holds only one of the order's rows still reports the whole
--      order, which is the straddle case - the aggregate is not page-scoped;
--   3. a row with no order carries null in all three, so the screen cannot
--      print a zero collection against a hand-in;
--   4. the sum of the per-order nets plus the rows that are not orders is
--      balance, exactly, on the same fixture;
--   5. every row of the order carries ended_at, the last bag's delivery, and a
--      row with no order carries none - the time the money tab dates a line by,
--      which the history tab dates the same order by (0148).
--
-- Runs as the authenticated role. Rolls back. Ids use the fe08 prefix.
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

insert into auth.users (id) values
  ('fe080000-0000-4000-8000-000000000001'), ('fe080000-0000-4000-8000-000000000002'),
  ('fe080000-0000-4000-8000-000000000003'), ('fe080000-0000-4000-8000-000000000004'),
  ('fe080000-0000-4000-8000-000000000005');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fe080000-0000-4000-8000-000000000001', 'google', true, 'Totals Customer', '01080000001', 't8-cust@test.example'),
  ('fe080000-0000-4000-8000-000000000002', 'google', true, 'Totals Rider', '01080000002', 't8-rider@test.example'),
  ('fe080000-0000-4000-8000-000000000003', 'google', true, 'Totals Admin', '01080000003', 't8-admin@test.example'),
  ('fe080000-0000-4000-8000-000000000004', 'google', true, 'Vendor A Staff', '01080000004', 't8-a@test.example'),
  ('fe080000-0000-4000-8000-000000000005', 'google', true, 'Vendor B Staff', '01080000005', 't8-b@test.example');
insert into user_roles (user_id, role, status) values
  ('fe080000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fe080000-0000-4000-8000-000000000003', 'admin', 'approved');
insert into riders (user_id, is_online) values ('fe080000-0000-4000-8000-000000000002', true);

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fe081000-0000-4000-8000-00000000000a', 'restaurant', 't8-a', '{"ar": "أ", "en": "A"}', 'active', 'platform_riders'),
  ('fe081000-0000-4000-8000-00000000000b', 'restaurant', 't8-b', '{"ar": "ب", "en": "B"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min) values
  ('fe082000-0000-4000-8000-00000000000a', 'fe081000-0000-4000-8000-00000000000a',
   'Main', 'Branch A St', array['0222222222'], 10),
  ('fe082000-0000-4000-8000-00000000000b', 'fe081000-0000-4000-8000-00000000000b',
   'Main', 'Branch B St', array['0222222223'], 10);
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b
   cross join generate_series(0, 6) w
   where b.id in ('fe082000-0000-4000-8000-00000000000a', 'fe082000-0000-4000-8000-00000000000b');
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fe081000-0000-4000-8000-00000000000a', 'fe080000-0000-4000-8000-000000000004', 'owner'),
  ('fe081000-0000-4000-8000-00000000000b', 'fe080000-0000-4000-8000-000000000005', 'owner');
insert into items (id, vendor_id, name) values
  ('fe083000-0000-4000-8000-00000000000a', 'fe081000-0000-4000-8000-00000000000a', '{"ar": "كشري", "en": "Koshari"}'),
  ('fe083000-0000-4000-8000-00000000000b', 'fe081000-0000-4000-8000-00000000000b', '{"ar": "بيتزا", "en": "Pizza"}');
insert into item_variants (id, item_id, label, price) values
  ('fe084000-0000-4000-8000-00000000000a', 'fe083000-0000-4000-8000-00000000000a', '{"en": "Large"}', 10000),
  ('fe084000-0000-4000-8000-00000000000b', 'fe083000-0000-4000-8000-00000000000b', '{"en": "Large"}', 5000);
insert into addresses (id, user_id, line, phone, location) values
  ('fe085000-0000-4000-8000-000000000001', 'fe080000-0000-4000-8000-000000000001',
   '12 Nile St', '01080000001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));

-- ===== the customer places the order: koshari x2 from A, pizza x1 from B =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe080000-0000-4000-8000-000000000001"}', false);
-- 106 and 107 both hold the order they build in a temp table called o, and a
-- session that runs the suite back to back keeps it: drop first so the pair
-- can run in one psql session as well as one file per session.
drop table if exists o;
drop table if exists o; create temp table o (id uuid);
grant all on o to authenticated;
insert into o select place_order('fe085000-0000-4000-8000-000000000001',
  '[{"variant_id": "fe084000-0000-4000-8000-00000000000a", "quantity": 2},
    {"variant_id": "fe084000-0000-4000-8000-00000000000b", "quantity": 1}]'::jsonb);

-- ===== both vendors cook, the rider claims both bags =====
select set_config('request.jwt.claims', '{"sub":"fe080000-0000-4000-8000-000000000004"}', false);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o)
  and p.vendor_id = 'fe081000-0000-4000-8000-00000000000a'), 'accept', 10);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o)
  and p.vendor_id = 'fe081000-0000-4000-8000-00000000000a'), 'ready');
select set_config('request.jwt.claims', '{"sub":"fe080000-0000-4000-8000-000000000005"}', false);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o)
  and p.vendor_id = 'fe081000-0000-4000-8000-00000000000b'), 'accept', 10);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o)
  and p.vendor_id = 'fe081000-0000-4000-8000-00000000000b'), 'ready');

select set_config('request.jwt.claims', '{"sub":"fe080000-0000-4000-8000-000000000002"}', false);
-- 0109 also builds a temp table called claim, and a session that runs the
-- suite back to back keeps it: drop first so the pair runs in either shape.
drop table if exists claim;
drop table if exists claim; create temp table claim as select rider_claim((select id from o)) as j;
grant all on claim to authenticated;

-- the A bag first: its delivery carries the fee and so the earning
drop table if exists pa; create temp table pa (id uuid);
grant all on pa to authenticated;
insert into pa select p.id from order_parts p where p.order_id = (select id from o)
  and p.vendor_id = 'fe081000-0000-4000-8000-00000000000a';
select rider_order_action((select id from pa), 'picked_up');
select rider_order_action((select id from pa), 'on_the_way');
select rider_order_action((select id from pa), 'delivered');
-- then the B bag: its own items only, no second fee and no second earning
drop table if exists pb; create temp table pb (id uuid);
grant all on pb to authenticated;
insert into pb select p.id from order_parts p where p.order_id = (select id from o)
  and p.vendor_id = 'fe081000-0000-4000-8000-00000000000b';
select rider_order_action((select id from pb), 'picked_up');
select rider_order_action((select id from pb), 'on_the_way');
select rider_order_action((select id from pb), 'delivered');

-- ===== 1. the order's three figures ride on every one of its rows =====
drop table if exists st; create temp table st as select rider_statement() as j;
grant all on st to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from st) = 3,
  'three rows on his account: two cash, one earning');
select t_assert((select bool_and((r ->> 'collected')::bigint = 28125)
                   from st, jsonb_array_elements(j -> 'rows') r),
  'every row of the order says he collected 28125 on it: 23125 and 5000');
select t_assert((select bool_and((r ->> 'earned')::bigint = 2500)
                   from st, jsonb_array_elements(j -> 'rows') r),
  'and that he earned 2500 on it, the fee less 20 percent commission');
select t_assert((select bool_and((r ->> 'net')::bigint = 25625)
                   from st, jsonb_array_elements(j -> 'rows') r),
  'and that it leaves him owing 25625: the 28125 he took less the 2500 he kept');
select t_assert((select bool_and(r ->> 'order_code' is not null)
                   from st, jsonb_array_elements(j -> 'rows') r),
  'all three rows name the order they belong to');

-- the header the screen prints above those rows is the same money
select t_assert((select (j ->> 'balance')::bigint from st) = 25625,
  'the header agrees with the row: balance 25625');
select t_assert((select (j ->> 'collected')::bigint from st) = 28125, 'collected 28125');
select t_assert((select (j ->> 'earned')::bigint from st) = 2500, 'earned 2500');

-- ===== 2. a page holding one of the order's rows still reports the order =====
-- The straddle: p_limit 1 returns only the newest row, the B bag's cash of
-- 5000. If the aggregate were page-scoped this row would read 5000 collected
-- and 0 earned, which is a different order's worth of money from the header.
drop table if exists st_one; create temp table st_one as select rider_statement(1) as j;
grant all on st_one to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from st_one) = 1,
  'a page of one holds one row');
select t_assert((select (r ->> 'collected')::bigint from st_one,
                        jsonb_array_elements(j -> 'rows') r) = 28125,
  'and still says the order collected 28125, not the 5000 on this row');
select t_assert((select (r ->> 'earned')::bigint from st_one,
                        jsonb_array_elements(j -> 'rows') r) = 2500,
  'and still says he earned 2500 on it, though this row is not the earning');
select t_assert((select (r ->> 'net')::bigint from st_one,
                        jsonb_array_elements(j -> 'rows') r) = 25625,
  'and still says it leaves him owing 25625');
select t_assert((select (r ->> 'ended_at')::timestamptz from st_one,
                        jsonb_array_elements(j -> 'rows') r)
                 = (select max(ev.at) from order_events ev
                      join order_parts p on p.id = ev.part_id
                     where p.order_id = (select id from o)
                       and ev.status_code = 'delivered'),
  'and still says when he finished the order');

-- ===== 1b. every row of the order says when he finished it =====
-- The money tab dates an order's line by the last bag's delivery, not by the
-- row's own created_at, which lands minutes later with the earning. The history
-- tab dates the same order from the same event (0148), so the two tabs cannot
-- show one order at two times.
select t_assert((select bool_and(r ->> 'ended_at' is not null)
                   from st, jsonb_array_elements(j -> 'rows') r
                  where r ->> 'order_code' is not null),
  'every row of the order carries the time he finished it');
select t_assert((select bool_and((r ->> 'ended_at')::timestamptz = (
                     select max(ev.at)
                       from order_events ev
                       join order_parts p on p.id = ev.part_id
                      where p.order_id = (select id from o)
                        and ev.status_code = 'delivered'))
                   from st, jsonb_array_elements(j -> 'rows') r
                  where r ->> 'order_code' is not null),
  'and it is the last bag''s delivery, the same instant the history tab prints');
select t_assert((select bool_and((r ->> 'ended_at')::timestamptz = (
                     select max(ev.at)
                       from order_events ev
                       join order_parts p on p.id = ev.part_id
                      where p.order_id = (select id from o)
                        and ev.status_code = 'delivered'))
                   from st, jsonb_array_elements(j -> 'rows') r),
  'a page holding one of the order''s rows still says the whole order ended then');

-- ===== 3. he hands in what he owes; the row that is not an order stays blank =
-- admin_settle refuses more than the balance, so he hands in the net.
select set_config('request.jwt.claims', '{"sub":"fe080000-0000-4000-8000-000000000003"}', false);
select t_assert(t_ms($q$select admin_settle('rider', 'fe080000-0000-4000-8000-000000000002', 25625)$q$) = 'ok',
  'the admin records the 25625 he hands over');
select set_config('request.jwt.claims', '{"sub":"fe080000-0000-4000-8000-000000000002"}', false);
drop table if exists st_hand; create temp table st_hand as select rider_statement() as j;
grant all on st_hand to authenticated;
select t_assert((select bool_and(r ->> 'collected' is null
                             and r ->> 'earned' is null
                             and r ->> 'net' is null
                             and r ->> 'ended_at' is null)
                   from st_hand, jsonb_array_elements(j -> 'rows') r
                  where r ->> 'entry_type' = 'settlement'),
  'the hand-in carries no collection, no earning, no order net and no end time');
select t_assert((select (r ->> 'amount')::bigint from st_hand, jsonb_array_elements(j -> 'rows') r
                  where r ->> 'entry_type' = 'settlement') = -25625,
  'and it carries its own amount, which is the whole of what it does to the balance');
select t_assert((select (j ->> 'balance')::bigint from st_hand) = 0,
  'the account is square after the hand-in');
-- the order's own figures do not move because he paid
select t_assert((select bool_and((r ->> 'net')::bigint = 25625)
                   from st_hand, jsonb_array_elements(j -> 'rows') r
                  where r ->> 'order_code' is not null),
  'the order still reads as the 25625 it left him owing');

-- ===== 4. the per-order figures and the rows that are not orders are balance =
-- Each order's net counted once (its rows repeat it), plus every amount that
-- belongs to no order, has to be the header's balance. This is the property
-- that stops a row and the figure above it telling a rider different things.
select t_assert((
  coalesce((select sum(net) from (
             select distinct r ->> 'order_code' as code, (r ->> 'net')::bigint as net
               from st_hand, jsonb_array_elements(j -> 'rows') r
              where r ->> 'order_code' is not null) d), 0)
  + coalesce((select sum((r ->> 'amount')::bigint)
                from st_hand, jsonb_array_elements(j -> 'rows') r
               where r ->> 'order_code' is null), 0)
  ) = (select (j ->> 'balance')::bigint from st_hand),
  'the page reconciles with its own header');

-- and over the whole history rather than one page: the same sum read straight
-- off the ledger, with the order nets computed independently of the function
select t_assert((
  coalesce((select sum(net) from (
             select sum(amount) filter (where entry_type <> 'settlement') as net
               from ledger_entries
              where account_type = 'rider'
                and account_id = 'fe080000-0000-4000-8000-000000000002'
                and order_id is not null
              group by order_id) o), 0)
  + coalesce((select sum(amount) from ledger_entries
               where account_type = 'rider'
                 and account_id = 'fe080000-0000-4000-8000-000000000002'
                 and order_id is null), 0)
  ) = (select (j ->> 'balance')::bigint from st_hand),
  'and the whole history reconciles: order nets plus non-order rows are balance');
reset role;

-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '25'::jsonb where key = 'commission_pct';
update settings set value = '3'::jsonb where key = 'max_vendors_per_cart';
rollback;
