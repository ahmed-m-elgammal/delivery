-- 0034: the customer vendor-card function. Hours are built from the current
-- Cairo time on all seven weekdays so the test never depends on the clock.
-- Weekday 0 = Sunday is the contract; the hours rows below use every day.
--
-- The fee setting this test asserts on is set here, not read from the ambient
-- state. 020_fee_edges.sql leaves base_delivery_fee nulled (it proves
-- calc_delivery_fee raises on a null base) and the single-session runner that
-- runs this suite on marketak-test strips 020's own rollback, so the null is
-- still in force by the time this file runs. Comparing against setting_num()
-- then compared NULL with NULL and failed. Setting it here makes the assertion
-- depend only on what this file does, and the literal keeps it that way.
begin;
update settings set value = '2500' where key = 'base_delivery_fee';
grant select, insert, update, delete on all tables in schema public to authenticated;
insert into vendors (id, type_code, slug, name, status, is_busy, created_at) values
  ('f7000000-0000-4000-8000-00000000000a', 'restaurant', 'cv-open',   '{"en": "Open"}',   'active',    false, now() - interval '60 days'),
  ('f7000000-0000-4000-8000-00000000000b', 'restaurant', 'cv-closed', '{"en": "Closed"}', 'active',    false, now() - interval '60 days'),
  ('f7000000-0000-4000-8000-00000000000c', 'market',     'cv-shift',  '{"en": "Shift"}',  'active',    true,  now()),
  ('f7000000-0000-4000-8000-00000000000d', 'store',      'cv-shut',   '{"en": "Shut"}',   'active',    false, now() - interval '60 days'),
  ('f7000000-0000-4000-8000-00000000000e', 'store',      'cv-draft',  '{"en": "Draft"}',  'draft',     false, now()),
  ('f7000000-0000-4000-8000-00000000000f', 'store',      'cv-susp',   '{"en": "Susp"}',   'suspended', false, now());
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('f7b00000-0000-4000-8000-00000000000a', 'f7000000-0000-4000-8000-00000000000a', 'a', 20),
  ('f7b00000-0000-4000-8000-00000000000b', 'f7000000-0000-4000-8000-00000000000b', 'b', 15),
  ('f7b00000-0000-4000-8000-00000000000c', 'f7000000-0000-4000-8000-00000000000c', 'c', 10),
  ('f7b00000-0000-4000-8000-00000000000d', 'f7000000-0000-4000-8000-00000000000d', 'd', 30);

-- local clock time in Cairo, the same basis the function uses
create temp table clk as
  select (now() at time zone 'Africa/Cairo')::time as t;

-- open: a window around now, every weekday (wraps past midnight when needed)
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'f7b00000-0000-4000-8000-00000000000a', w, (select t - interval '1 hour' from clk),
         (select t + interval '1 hour' from clk) from generate_series(0, 6) w;
-- closed: a window that starts in two hours
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'f7b00000-0000-4000-8000-00000000000b', w, (select t + interval '2 hours' from clk),
         (select t + interval '3 hours' from clk) from generate_series(0, 6) w;
-- split shift: one row that does not contain now, one that does
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'f7b00000-0000-4000-8000-00000000000c', w, (select t + interval '2 hours' from clk),
         (select t + interval '3 hours' from clk) from generate_series(0, 6) w;
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'f7b00000-0000-4000-8000-00000000000c', w, (select t - interval '30 minutes' from clk),
         (select t + interval '30 minutes' from clk) from generate_series(0, 6) w;
-- shut: inside its hours, but a closure covers now
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'f7b00000-0000-4000-8000-00000000000d', w, (select t - interval '1 hour' from clk),
         (select t + interval '1 hour' from clk) from generate_series(0, 6) w;
insert into branch_closures (branch_id, starts_at, ends_at, reason) values
  ('f7b00000-0000-4000-8000-00000000000d', now() - interval '10 minutes', now() + interval '10 minutes', '{"en": "test"}');

-- a week-long closure: next opening is after the closure, not tomorrow
insert into vendors (id, type_code, slug, name, status, created_at) values
  ('f7000000-0000-4000-8000-000000000010', 'store', 'cv-week', '{"en": "Week"}', 'active', now() - interval '60 days');
insert into vendor_branches (id, vendor_id, name) values
  ('f7b00000-0000-4000-8000-000000000010', 'f7000000-0000-4000-8000-000000000010', 'g');
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'f7b00000-0000-4000-8000-000000000010', w, (select t + interval '2 hours' from clk),
         (select t + interval '3 hours' from clk) from generate_series(0, 6) w;
insert into branch_closures (branch_id, starts_at, ends_at, reason) values
  ('f7b00000-0000-4000-8000-000000000010', now() - interval '1 day', now() + interval '3 days', '{"en": "week"}');

-- orders: two real parts and one cancelled and one rejected for vendor a
insert into auth.users (id) values ('f7111111-1111-4111-8111-111111111111');
insert into users (id, auth_provider) values ('f7111111-1111-4111-8111-111111111111', 'google');
insert into orders (id, customer_id) values
  ('f7c00000-0000-4000-8000-000000000001', 'f7111111-1111-4111-8111-111111111111');
insert into order_parts (order_id, vendor_id, flow_code, status_code) values
  ('f7c00000-0000-4000-8000-000000000001', 'f7000000-0000-4000-8000-00000000000a', 'delivery_platform', 'placed'),
  ('f7c00000-0000-4000-8000-000000000001', 'f7000000-0000-4000-8000-00000000000a', 'delivery_platform', 'delivered'),
  ('f7c00000-0000-4000-8000-000000000001', 'f7000000-0000-4000-8000-00000000000a', 'delivery_platform', 'cancelled'),
  ('f7c00000-0000-4000-8000-000000000001', 'f7000000-0000-4000-8000-00000000000a', 'delivery_platform', 'rejected');

create temp table cards as select * from catalog_vendor_cards();

select t_assert((select count(*) from cards where vendor_id::text like 'f7000000%') = 5, 'only this test''s five active vendors appear');
select t_assert(not exists (select 1 from cards where vendor_id in
  ('f7000000-0000-4000-8000-00000000000e', 'f7000000-0000-4000-8000-00000000000f')),
  'draft and suspended vendors never appear');
select t_assert((select is_open from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000a'),
  'a vendor inside its hours is open');
select t_assert(not (select is_open from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000b'),
  'a vendor outside its hours is closed');
select t_assert((select next_open_at from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000b')
  between now() + interval '119 minutes' and now() + interval '121 minutes',
  'a closed vendor reports when it opens next');
select t_assert((select is_open from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000c'),
  'split shift: the row that contains now opens the vendor');
select t_assert(not (select is_open from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000d'),
  'a closure covering now closes the vendor');
select t_assert((select is_busy from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000c'),
  'the busy flag passes through');
select t_assert((select prep_time_min from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000a') = 20,
  'prep minutes come from the branch');
select t_assert((select from_fee from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000a')
  = 2500, 'from fee is the base delivery fee');
select t_assert((select is_new from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000c'),
  'a vendor created today is new');
select t_assert(not (select is_new from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000a'),
  'a vendor created 60 days ago is not new');
select t_assert((select recent_orders from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000a') = 2,
  'recent orders count placed and delivered parts, not cancelled or rejected ones');
select t_assert((select recent_orders from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000b') = 0,
  'no orders means zero recent orders');
select t_assert((select next_open_at from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000a') is null,
  'an open vendor reports no next opening');
select t_assert((select next_open_at from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000d')
  between now() + interval '9 minutes' and now() + interval '11 minutes',
  'inside its hours but under a closure: next opening is the end of the closure');
select t_assert((select next_open_at from cards where vendor_id = 'f7000000-0000-4000-8000-000000000010')
  > now() + interval '3 days',
  'a week-long closure moves the next opening past the closure');
select t_assert((select next_open_at from cards where vendor_id = 'f7000000-0000-4000-8000-000000000010')
  < now() + interval '5 days',
  'and not further than the first window after it');

-- one vendor's card, the same row as in the full list; category names ride along
insert into categories (vendor_id, name, sort_order) values
  ('f7000000-0000-4000-8000-00000000000a', '{"ar": "ب", "en": "B"}', 2),
  ('f7000000-0000-4000-8000-00000000000a', '{"ar": "أ", "en": "A"}', 1);
select t_assert((select count(*) from catalog_vendor_cards('f7000000-0000-4000-8000-00000000000a')) = 1,
  'a single vendor id returns only that vendor');
select t_assert((select count(*) from catalog_vendor_cards('f7000000-0000-4000-8000-00000000000e')) = 0,
  'a draft vendor is not reachable by id either');
select t_assert((select category_names from catalog_vendor_cards('f7000000-0000-4000-8000-00000000000a'))
  = '[{"ar": "أ", "en": "A"}, {"ar": "ب", "en": "B"}]'::jsonb, 'category names come in sort order');
select t_assert((select next_open_local from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000b')
  = (select next_open_at at time zone 'Africa/Cairo' from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000b'),
  'the next opening is also given as Cairo wall-clock time');
select t_assert((select next_open_local from cards where vendor_id = 'f7000000-0000-4000-8000-00000000000a') is null,
  'and is null for an open vendor');

-- the single definition of open, used by the cards and by place_order
select t_assert(vendor_is_open('f7000000-0000-4000-8000-00000000000a'), 'vendor_is_open: inside hours');
select t_assert(not vendor_is_open('f7000000-0000-4000-8000-00000000000b'), 'vendor_is_open: outside hours');
select t_assert(not vendor_is_open('f7000000-0000-4000-8000-00000000000d'), 'vendor_is_open: closure');
select t_assert(vendor_is_open('f7000000-0000-4000-8000-00000000000a', now() + interval '30 minutes'), 'vendor_is_open: later today, still inside');
select t_assert(not vendor_is_open('f7000000-0000-4000-8000-00000000000a', now() + interval '3 hours'), 'vendor_is_open: later, outside the window');
select t_assert(not vendor_is_open('f7000000-0000-4000-8000-0000000000ff'), 'vendor_is_open: unknown vendor is not open');
select t_assert(not has_function_privilege('anon', 'vendor_is_open(uuid, timestamptz)', 'execute')
  and not has_function_privilege('authenticated', 'vendor_is_open(uuid, timestamptz)', 'execute'),
  'no client role can call vendor_is_open directly');

-- the new setting is a row, not a constant
select t_assert((select count(*) from settings where key = 'new_vendor_days') = 1, 'new_vendor_days exists');

-- a customer can call the function, but still cannot read the settings behind it
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f7111111-1111-4111-8111-111111111111"}', false);
select t_assert((select count(*) from catalog_vendor_cards() where vendor_id::text like 'f7000000%') = 5, 'a customer reads the five cards');
select t_assert((select from_fee from catalog_vendor_cards() where vendor_id = 'f7000000-0000-4000-8000-00000000000a') is not null,
  'the customer still gets the from fee through the function');
select t_assert((select count(*) from settings where key in ('base_delivery_fee', 'eta_speed_kmh', 'new_vendor_days')) = 0,
  'a customer cannot read those settings directly, so the function is the only path');
reset role;

-- anon (guests browse) can call it too, and cannot read the settings either.
-- The role must exist: this assertion cannot silently skip.
select t_assert(exists (select 1 from pg_roles where rolname = 'anon'), 'the anon role exists');
set role anon;
select t_assert((select count(*) from catalog_vendor_cards() where vendor_id::text like 'f7000000%') = 5,
  'anon reads the five cards');
select t_assert((select count(*) from settings where key in ('base_delivery_fee', 'eta_speed_kmh', 'new_vendor_days')) = 0,
  'anon cannot read those settings directly');
reset role;
rollback;
