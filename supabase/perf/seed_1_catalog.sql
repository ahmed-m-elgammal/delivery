-- seed_1_catalog.sql: people and catalog at a city-launch size.
--
-- The budget job (ci.yml, job perf-budgets) needs a database that looks like the
-- one the app will meet on its first month in Arish: one city, dozens of
-- vendors, a fleet, and a customer base that has already ordered for months.
-- 002_hot_paths.sql builds its own volume inside a rolled-back transaction and
-- only asks about plan shapes; this seed is committed, so the timed paths run
-- against the same rows every time and a budget can be compared to yesterday's.
--
-- Numbers, and why these ones:
--   1500 customers   a first-month city customer base
--   40 vendors       34 platform-rider vendors, 6 own-rider vendors
--   240 categories   6 per vendor, 25 items each -> 1000 items, 2000 variants
--   80 platform riders, 24 of them online, plus 18 riders of the own-rider
--   vendors (3 each). The fleet is the part of the data that rider_pool and
--   the dispatch board have to walk.
--   40,000 orders    written by seed_2_history.sql over 111 days,
--   about 360 a day, which is what a launched city does, not a demo.
--
-- Every id carries a prefix so a reader can tell a seeded row from a real one:
--   c0.. customer, e0.. platform rider, e1.. vendor rider, b0.. vendor staff,
--   aa.. admin, f0.. vendor, f1.. branch, f2.. category, f3.. item, f4.. variant.
--
-- Loaded with triggers off (session_replication_role = replica): these rows are
-- history, and the triggers that would fire on them are exactly the work the
-- measured paths do for real. Re-run safe: it truncates what it seeds.

begin;
set local session_replication_role = replica;

-- children first, and every table that points at a seeded order named here:
-- the bulk load runs with foreign-key triggers off, so a delete does not
-- cascade and an orphan would survive into the next run
delete from order_item_price_events
 where order_item_id in (select id from order_items where part_id::text like 'd1%');
delete from order_events where order_id::text like 'd0000000-%';
delete from notifications where order_id::text like 'd0000000-%';
delete from promo_uses where order_id::text like 'd0000000-%';
delete from order_requests where order_id::text like 'd0000000-%';
delete from ledger_entries where order_id::text like 'd0000000-%'
   or account_id::text like 'e0000000-%' or account_id::text like 'f0000000-%';
delete from settlements where id::text like 'f9000000-%';
delete from order_items where part_id::text like 'd1%';
delete from order_parts where id::text like 'd1%';
delete from orders where id::text like 'd0000000-%';
delete from promo_uses where promo_id::text like 'f8000000-%';
delete from promos where id::text like 'f8000000-%';
delete from rider_locations where rider_id::text like 'e0000000-%';
delete from shifts where rider_id::text like 'e0%';
delete from riders where user_id::text like 'e0%' or user_id::text like 'e1%';
delete from addresses where user_id::text like 'c0000000-%';
delete from item_variants where id::text like 'f4000000-%';
delete from items where id::text like 'f3000000-%';
delete from categories where id::text like 'f2000000-%';
delete from branch_hours where branch_id::text like 'f1000000-%';
delete from vendor_branches where id::text like 'f1000000-%';
delete from vendor_staff where vendor_id::text like 'f0000000-%';
delete from vendors where id::text like 'f0000000-%';
delete from user_roles where user_id::text like 'c0000000-%'
   or user_id::text like 'e0%' or user_id::text like 'e1%'
   or user_id::text like 'b0000000-%' or user_id::text like 'aaaa0000-%';
delete from users where id::text like 'c0000000-%'
   or id::text like 'e0%' or id::text like 'e1%'
   or id::text like 'b0000000-%' or id::text like 'aaaa0000-%';
delete from auth.users where id::text like 'c0000000-%'
   or id::text like 'e0%' or id::text like 'e1%'
   or id::text like 'b0000000-%' or id::text like 'aaaa0000-%';

-- ------------------------------------------------------------------ people
insert into auth.users (id)
select ('c0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid from generate_series(1, 1500) g
union all select ('e0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid from generate_series(1, 80) g
union all select ('e1000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid from generate_series(1, 18) g
union all select ('b0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid from generate_series(1, 40) g
union all select 'aaaa0000-0000-0000-0000-000000000001'::uuid;

insert into users (id, auth_provider, profile_complete, display_name, phone, created_at)
select ('c0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, 'google', true,
       'Customer ' || g, '0100' || lpad(g::text, 7, '0'), now() - interval '200 days'
  from generate_series(1, 1500) g
union all
select ('e0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, 'google', true,
       'Rider ' || g, '0110' || lpad(g::text, 7, '0'), now() - interval '180 days'
  from generate_series(1, 80) g
union all
select ('e1000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, 'google', true,
       'Vendor rider ' || g, '0111' || lpad(g::text, 7, '0'), now() - interval '180 days'
  from generate_series(1, 18) g
union all
select ('b0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, 'google', true,
       'Vendor staff ' || g, '0120' || lpad(g::text, 7, '0'), now() - interval '190 days'
  from generate_series(1, 40) g
union all
select 'aaaa0000-0000-0000-0000-000000000001'::uuid, 'google', true,
       'Admin', '01000000000', now() - interval '200 days';

insert into user_roles (user_id, role, status)
select ('c0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, 'customer', 'approved'
  from generate_series(1, 1500) g
union all
select ('e0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, 'rider', 'approved'
  from generate_series(1, 80) g
union all
select ('e1000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, 'rider', 'approved'
  from generate_series(1, 18) g
union all
select ('b0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, 'vendor_staff', 'approved'
  from generate_series(1, 40) g
union all
select 'aaaa0000-0000-0000-0000-000000000001'::uuid, 'admin', 'approved';

-- riders: 24 of the 80 platform riders are online right now, which is what
-- rider_pool reads before it counts a single part
insert into riders (user_id, vendor_id, is_online)
select ('e0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, null, (g % 10 <= 2)
  from generate_series(1, 80) g
union all
select ('e1000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       ('f0000000-0000-0000-0000-' || lpad((4 + 6 * ((g - 1) / 3))::text, 12, '0'))::uuid,
       false
  from generate_series(1, 18) g;

insert into shifts (id, rider_id, started_at)
select ('f7000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       ('e0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       now() - interval '3 hours'
  from generate_series(1, 80) g where g % 10 <= 2;

update riders r set current_shift_id = s.id
  from shifts s
 where s.rider_id = r.user_id and r.user_id::text like 'e0000000-%' and r.is_online;

-- one position per online rider, scattered around the city centre
insert into rider_locations (rider_id, location, accuracy_m, updated_at)
select ('e0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       st_setsrid(st_makepoint(33.7984 + (g % 17) * 0.004, 31.1315 + (g % 11) * 0.004), 4326)::geography,
       8, now() - interval '20 seconds'
  from generate_series(1, 80) g where g % 10 <= 2;

-- --------------------------------------------------------------- addresses
insert into addresses (id, user_id, label, line, phone, location, is_default)
select ('c1000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       ('c0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       'home', 'Street ' || (g % 200) || ', Arish',
       '0100' || lpad(g::text, 7, '0'),
       st_setsrid(st_makepoint(33.7984 + ((g % 37) - 18) * 0.003,
                               31.1315 + ((g % 23) - 11) * 0.003), 4326)::geography,
       true
  from generate_series(1, 1500) g;

-- ----------------------------------------------------------------- vendors
insert into vendors (id, type_code, slug, name, status, delivery_mode, supports_delivery,
                     supports_pickup, created_at)
select ('f0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       (array['restaurant', 'market', 'supermarket', 'store'])[1 + g % 4],
       'launch-' || g,
       jsonb_build_object('en', 'Vendor ' || g, 'ar', 'تاجر ' || g),
       'active',
       case when g in (4, 10, 16, 22, 28, 34) then 'own_riders' else 'platform_riders' end,
       true, true, now() - interval '150 days'
  from generate_series(1, 40) g;

insert into vendor_staff (vendor_id, user_id, staff_role)
select ('f0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       ('b0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, 'owner'
  from generate_series(1, 40) g;

insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min,
                             is_active, created_at)
select ('f1000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       ('f0000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       'Branch ' || g, 'Street ' || g || ', Arish', array['0120' || lpad(g::text, 7, '0')],
       st_setsrid(st_makepoint(33.7984 + ((g % 13) - 6) * 0.006,
                               31.1315 + ((g % 9) - 4) * 0.006), 4326)::geography,
       15, true, now() - interval '150 days'
  from generate_series(1, 40) g;

-- every branch open all day, every day: place_order refuses a closed vendor and
-- the measured paths must not depend on the hour the job runs. 00:00 to 00:00
-- is the suite's around-the-clock window (closes <= opens runs to midnight and
-- on); 00:00 to 23:59 left the last minute of the day closed, and the hour the
-- clocks go back left a whole repeated hour closed.
insert into branch_hours (branch_id, weekday, opens, closes)
select ('f1000000-0000-0000-0000-' || lpad(b::text, 12, '0'))::uuid, d, '00:00', '00:00'
  from generate_series(1, 40) b, generate_series(0, 6) d;

insert into categories (id, vendor_id, name, sort_order)
select ('f2000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       ('f0000000-0000-0000-0000-' || lpad((((g - 1) / 6) + 1)::text, 12, '0'))::uuid,
       jsonb_build_object('en', 'Category ' || g, 'ar', 'قسم ' || g), g % 6
  from generate_series(1, 240) g;

insert into items (id, vendor_id, category_id, name, description, is_available, needs_preparation,
                   sort_order, created_at)
select ('f3000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       ('f0000000-0000-0000-0000-' || lpad((((g - 1) / 25) + 1)::text, 12, '0'))::uuid,
       ('f2000000-0000-0000-0000-'
        || lpad(((((g - 1) / 25)) * 6 + ((g % 6) + 1))::text, 12, '0'))::uuid,
       jsonb_build_object('en', 'Item ' || g, 'ar', 'صنف ' || g),
       jsonb_build_object('en', 'A dish', 'ar', 'طبق'),
       true, (g % 8 <> 0), g % 10, now() - interval '150 days'
  from generate_series(1, 1000) g;

insert into item_variants (id, item_id, label, price, is_available, sort_order)
select ('f4000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       ('f3000000-0000-0000-0000-' || lpad((((g - 1) / 2) + 1)::text, 12, '0'))::uuid,
       jsonb_build_object('en', case when g % 2 = 1 then 'Regular' else 'Large' end,
                          'ar', case when g % 2 = 1 then 'عادي' else 'كبير' end),
       3000 + (g % 20) * 500, true, g % 2
  from generate_series(1, 2000) g;

insert into promos (id, code, source, applies_to, discount_type, value, max_discount,
                    starts_at, expires_at, reuse_mode, status, approved_by, funded_by)
select ('f8000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
       'LAUNCH' || g, 'platform', 'delivery_fee', 'percent', 50, 2000,
       now() - interval '30 days', now() + interval '30 days', 'single_use', 'active',
       'aaaa0000-0000-0000-0000-000000000001', 'platform'
  from generate_series(1, 3) g;

analyze;
commit;
