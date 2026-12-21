-- 107: the rider's history read (0148).
--
-- One two-vendor order carried to the end, then the history the app draws for
-- it: the order's code, the status it ended in, the time it ended, and nothing
-- about money. Three things this file has to prove, because the tab is one
-- line per order and a rider reads it as a list of what he did:
--   1. a two-part order is ONE row, not one per bag, and it appears only when
--      every part of it is terminal - one bag delivered while the other is
--      still on the way is not a finished order;
--   2. the row is dated by the last bag's delivery, the same event the money
--      tab dates the same order by (0147);
--   3. nothing about money is in the payload, and a rider who has finished
--      nothing gets an empty list rather than an error or a row.
--
-- Runs as the authenticated role. Rolls back. Ids use the fe09 prefix.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
-- order_code is revoked from public and anon by 0134, so the assertion that the
-- row names the order has to be allowed to read the expected code. This grant is
-- inside the test's transaction and rolls back with it.
grant execute on function order_code(uuid) to authenticated;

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
  ('fe090000-0000-4000-8000-000000000001'), ('fe090000-0000-4000-8000-000000000002'),
  ('fe090000-0000-4000-8000-000000000004'), ('fe090000-0000-4000-8000-000000000005');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fe090000-0000-4000-8000-000000000001', 'google', true, 'History Customer', '01090000001', 'h9-cust@test.example'),
  ('fe090000-0000-4000-8000-000000000002', 'google', true, 'History Rider', '01090000002', 'h9-rider@test.example'),
  ('fe090000-0000-4000-8000-000000000004', 'google', true, 'History Vendor A', '01090000004', 'h9-a@test.example'),
  ('fe090000-0000-4000-8000-000000000005', 'google', true, 'History Vendor B', '01090000005', 'h9-b@test.example');
insert into user_roles (user_id, role, status) values
  ('fe090000-0000-4000-8000-000000000002', 'rider', 'approved');
insert into riders (user_id, is_online) values ('fe090000-0000-4000-8000-000000000002', true);

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fe091000-0000-4000-8000-00000000000a', 'restaurant', 'h9-a', '{"ar": "أ", "en": "A"}', 'active', 'platform_riders'),
  ('fe091000-0000-4000-8000-00000000000b', 'restaurant', 'h9-b', '{"ar": "ب", "en": "B"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min) values
  ('fe092000-0000-4000-8000-00000000000a', 'fe091000-0000-4000-8000-00000000000a',
   'Main', 'Branch A St', array['0222222222'], 10),
  ('fe092000-0000-4000-8000-00000000000b', 'fe091000-0000-4000-8000-00000000000b',
   'Main', 'Branch B St', array['0222222223'], 10);
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b
   cross join generate_series(0, 6) w
   where b.id in ('fe092000-0000-4000-8000-00000000000a', 'fe092000-0000-4000-8000-00000000000b');
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fe091000-0000-4000-8000-00000000000a', 'fe090000-0000-4000-8000-000000000004', 'owner'),
  ('fe091000-0000-4000-8000-00000000000b', 'fe090000-0000-4000-8000-000000000005', 'owner');
insert into items (id, vendor_id, name) values
  ('fe093000-0000-4000-8000-00000000000a', 'fe091000-0000-4000-8000-00000000000a', '{"ar": "كشري", "en": "Koshari"}'),
  ('fe093000-0000-4000-8000-00000000000b', 'fe091000-0000-4000-8000-00000000000b', '{"ar": "بيتزا", "en": "Pizza"}');
insert into item_variants (id, item_id, label, price) values
  ('fe094000-0000-4000-8000-00000000000a', 'fe093000-0000-4000-8000-00000000000a', '{"en": "Large"}', 10000),
  ('fe094000-0000-4000-8000-00000000000b', 'fe093000-0000-4000-8000-00000000000b', '{"en": "Large"}', 5000);
insert into addresses (id, user_id, line, phone, location) values
  ('fe095000-0000-4000-8000-000000000001', 'fe090000-0000-4000-8000-000000000001',
   '12 Nile St', '01090000001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));

-- ===== a rider who has finished nothing =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe090000-0000-4000-8000-000000000002"}', false);
drop table if exists h_empty; create temp table h_empty as select rider_order_history() as j;
grant all on h_empty to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from h_empty) = 0,
  'nothing finished: an empty list, not an error');

-- ===== the customer places a two-vendor order =====
select set_config('request.jwt.claims', '{"sub":"fe090000-0000-4000-8000-000000000001"}', false);
-- 106 and 107 both hold the order they build in a temp table called o, and a
-- session that runs the suite back to back keeps it: drop first so the pair
-- can run in one psql session as well as one file per session.
drop table if exists o;
drop table if exists o; create temp table o (id uuid);
grant all on o to authenticated;
insert into o select place_order('fe095000-0000-4000-8000-000000000001',
  '[{"variant_id": "fe094000-0000-4000-8000-00000000000a", "quantity": 1},
    {"variant_id": "fe094000-0000-4000-8000-00000000000b", "quantity": 1}]'::jsonb);

-- both vendors cook
select set_config('request.jwt.claims', '{"sub":"fe090000-0000-4000-8000-000000000004"}', false);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o)
  and p.vendor_id = 'fe091000-0000-4000-8000-00000000000a'), 'accept', 10);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o)
  and p.vendor_id = 'fe091000-0000-4000-8000-00000000000a'), 'ready');
select set_config('request.jwt.claims', '{"sub":"fe090000-0000-4000-8000-000000000005"}', false);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o)
  and p.vendor_id = 'fe091000-0000-4000-8000-00000000000b'), 'accept', 10);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o)
  and p.vendor_id = 'fe091000-0000-4000-8000-00000000000b'), 'ready');

-- the rider claims both bags and starts
select set_config('request.jwt.claims', '{"sub":"fe090000-0000-4000-8000-000000000002"}', false);
-- 0109 also builds a temp table called claim, and a session that runs the
-- suite back to back keeps it: drop first so the pair runs in either shape.
drop table if exists claim;
drop table if exists claim; create temp table claim as select rider_claim((select id from o)) as j;
grant all on claim to authenticated;
drop table if exists pa; create temp table pa (id uuid);
grant all on pa to authenticated;
insert into pa select p.id from order_parts p where p.order_id = (select id from o)
  and p.vendor_id = 'fe091000-0000-4000-8000-00000000000a';
drop table if exists pb; create temp table pb (id uuid);
grant all on pb to authenticated;
insert into pb select p.id from order_parts p where p.order_id = (select id from o)
  and p.vendor_id = 'fe091000-0000-4000-8000-00000000000b';
select rider_order_action((select id from pa), 'picked_up');
select rider_order_action((select id from pa), 'on_the_way');

-- a live delivery is not history yet
drop table if exists h_live; create temp table h_live as select rider_order_history() as j;
grant all on h_live to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from h_live) = 0,
  'a part still on the way is not in the history');

-- ===== one bag delivered, the other still with him: still not history =====
select rider_order_action((select id from pa), 'delivered');
drop table if exists h_half; create temp table h_half as select rider_order_history() as j;
grant all on h_half to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from h_half) = 0,
  'one bag delivered while the other is still to come is not a finished order');

-- ===== the second bag lands: the order is one row =====
select rider_order_action((select id from pb), 'picked_up');
select rider_order_action((select id from pb), 'on_the_way');
select rider_order_action((select id from pb), 'delivered');

drop table if exists h; create temp table h as select rider_order_history() as j;
grant all on h to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from h) = 1,
  'a two-part order is one row in the history, not one per bag');
select t_assert((select (r ->> 'order_code') from h, jsonb_array_elements(j -> 'rows') r)
                 = order_code((select id from o)),
  'the row names the order the rider carried');
select t_assert((select (r ->> 'status_code') from h, jsonb_array_elements(j -> 'rows') r) = 'delivered',
  'and the status it ended in');
select t_assert((select (r ->> 'at') from h, jsonb_array_elements(j -> 'rows') r) is not null,
  'and the time it ended, which is what makes it a record');
select t_assert((select (r ->> 'id')::bigint from h, jsonb_array_elements(j -> 'rows') r) > 0,
  'the row carries the key the cursor pages by');

-- the time is the LAST bag's delivery, and the key is that bag's event: the
-- same event rider_statement dates the money tab's line by
select t_assert((select (r ->> 'id')::bigint from h, jsonb_array_elements(j -> 'rows') r)
                 = (select max(ev.id) from order_events ev
                     where ev.part_id = (select id from pb) and ev.status_code = 'delivered'),
  'the key is the event that finished the order, the second bag');
select t_assert((select (r ->> 'at')::timestamptz from h, jsonb_array_elements(j -> 'rows') r)
                 = (select max(ev.at) from order_events ev
                     where ev.part_id in (select id from pa union select id from pb)
                       and ev.status_code = 'delivered'),
  'and the row is dated by the last bag delivered');
select t_assert((select (r ->> 'at')::timestamptz from h, jsonb_array_elements(j -> 'rows') r)
                 = (select (r2 ->> 'ended_at')::timestamptz
                      from rider_statement() s2, jsonb_array_elements(s2 -> 'rows') r2
                     where r2 ->> 'order_code' = order_code((select id from o))
                     limit 1),
  'and the money tab dates the same order by the same instant');

-- no money in this payload: the money tab is the one that answers that
select t_assert(not exists (
    select 1 from h, jsonb_array_elements(j -> 'rows') r,
         jsonb_object_keys(r) k
     where k in ('amount', 'balance', 'collected', 'earned', 'net')),
  'the history row carries no amount of any kind');

-- ===== the page is keyed, and the cursor walks back =====
drop table if exists h_before; create temp table h_before as select rider_order_history(20, 1) as j;
grant all on h_before to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from h_before) = 0,
  'a cursor below the first key returns nothing rather than the same page again');
reset role;

-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '25'::jsonb where key = 'commission_pct';
update settings set value = '3'::jsonb where key = 'max_vendors_per_cart';
rollback;
