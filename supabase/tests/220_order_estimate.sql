-- 0220: the delivery estimate the tracking screen prints as "about X min".
--
-- What is asserted, in this order:
--   1. the shape: whole minutes and one sentence per language, all from the same
--      number, and the floor is one minute rather than "about 0 min".
--   2. travel: straight line from the branch pin, times distance_factor,
--      divided by eta_speed_kmh.
--   3. preparation: it counts down from accepted_at, ready_at ends it, and
--      unknown preparation is unknown rather than zero - a part before its
--      vendor answered, or one from a branch that never set a prep time, answers
--      with nothing at all rather than quoting travel alone. A part with nothing
--      to prepare is the exception: zero is the truth there.
--   4. a two-vendor order answers with the slowest bag, not a sum.
--   5. nothing to estimate is null, never zero: no customer pin, no speed
--      setting, no part still moving, a branch with no pin, a pickup order, and
--      a two-vendor order where only one of the two branches has a pin.
--   6. it is the customer's own order: another customer is refused, an admin
--      may read it, and an id that does not exist is its own code.
-- Self-contained: ids use the fc212 prefix, and it rolls back.
--
-- The geometry is latitude-only on purpose. Branch A sits on 30.0400 and the
-- addresses sit at 30.0400, 30.0500 and 30.0600 on the same meridian, so the
-- distance is one degree step of latitude (about 1.11 km per 0.01 degrees) and
-- the arithmetic in the assertions is the same on any PostGIS build. Travel at
-- 25 km/h with the 1.3 factor is 3.469 minutes per 0.01 degrees, so 0.01 is
-- "about 4 min" and 0.02 is "about 7 min".
reset role;
begin;
do $wrap$
begin
  execute $fn$
    create or replace function auth.uid() returns uuid language sql stable as $body$
      select coalesce(
        nullif(current_setting('request.jwt.claim.sub', true), ''),
        nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
    $body$
  $fn$;
exception when insufficient_privilege then
  raise notice 'auth.uid replacement skipped (read-only auth schema)';
end $wrap$;
do $wrap$
begin
  execute 'grant usage on schema auth to authenticated';
  execute 'grant execute on function auth.uid() to authenticated';
exception when insufficient_privilege then
  raise notice 'auth schema grants skipped (managed Supabase)';
end $wrap$;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage on all sequences in schema public to authenticated;

-- the two settings this reads, pinned here so the arithmetic below is the
-- test's and not whatever the seed becomes. Inserted rather than updated, so the
-- file does not depend on another file having left the rows in place.
insert into settings (key, value, description) values
  ('eta_speed_kmh', '25'::jsonb, 'Speed used for the delivery time estimate'),
  ('distance_factor', '1.3'::jsonb, 'Straight-line distance multiplier')
on conflict (key) do update set value = excluded.value;

-- 1 the customer, 2 another customer, 3 an admin
insert into auth.users (id) values
  ('fc212000-0000-4000-8000-000000000001'),
  ('fc212000-0000-4000-8000-000000000002'),
  ('fc212000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc212000-0000-4000-8000-000000000001', 'google', true, 'Customer 212', '01000002201'),
  ('fc212000-0000-4000-8000-000000000002', 'google', true, 'Other 212', '01000002202'),
  ('fc212000-0000-4000-8000-000000000003', 'google', true, 'Admin 212', '01000002203');
insert into user_roles (user_id, role, status) values
  ('fc212000-0000-4000-8000-000000000003', 'admin', 'approved');

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fc212b00-0000-4000-8000-00000000000a', 'restaurant', 'estimate-212-a',
   '{"ar": "أ", "en": "Vendor A"}', 'active', 'platform_riders'),
  ('fc212b00-0000-4000-8000-00000000000b', 'restaurant', 'estimate-212-b',
   '{"ar": "ب", "en": "Vendor B"}', 'active', 'platform_riders');
-- A on 30.0400, B on 30.0600 (0.02 north), C with no pin at all
insert into vendor_branches (id, vendor_id, name, address, phones, location) values
  ('fc212c00-0000-4000-8000-00000000000a', 'fc212b00-0000-4000-8000-00000000000a',
   'Main', '9 Road 233', array['0222222222'],
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography),
  ('fc212c00-0000-4000-8000-00000000000b', 'fc212b00-0000-4000-8000-00000000000b',
   'Main', '11 Road 233', array['0222222223'],
   st_setsrid(st_makepoint(31.2500, 30.0600), 4326)::geography),
  ('fc212c00-0000-4000-8000-00000000000c', 'fc212b00-0000-4000-8000-00000000000a',
   'No Pin', '13 Road 233', array['0222222224'], null);

-- one order per case. o1 is the degenerate one (address on the branch pin, so
-- travel is zero and the answer is the preparation alone).
insert into orders (id, customer_id, address_line, address_phone, address_location,
                    items_total, delivery_fee_total, total_payable) values
  ('fc212d00-0000-4000-8000-000000000001', 'fc212000-0000-4000-8000-000000000001',
   '1 Same Point', '01099992121',
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography, 5000, 2000, 7000),
  ('fc212d00-0000-4000-8000-000000000002', 'fc212000-0000-4000-8000-000000000001',
   '2 One Step North', '01099992122',
   st_setsrid(st_makepoint(31.2500, 30.0500), 4326)::geography, 5000, 2000, 7000),
  ('fc212d00-0000-4000-8000-000000000003', 'fc212000-0000-4000-8000-000000000001',
   '3 No Pin', '01099992123', null, 5000, 2000, 7000),
  ('fc212d00-0000-4000-8000-000000000004', 'fc212000-0000-4000-8000-000000000001',
   '4 Delivered', '01099992124',
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography, 5000, 2000, 7000),
  ('fc212d00-0000-4000-8000-000000000005', 'fc212000-0000-4000-8000-000000000001',
   '5 Two Vendors', '01099992125',
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography, 9000, 2000, 11000),
  ('fc212d00-0000-4000-8000-000000000006', 'fc212000-0000-4000-8000-000000000001',
   '6 Branch No Pin', '01099992126',
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography, 5000, 2000, 7000),
  ('fc212d00-0000-4000-8000-000000000007', 'fc212000-0000-4000-8000-000000000001',
   '7 Pickup', '01099992127',
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography, 5000, 0, 5000),
  ('fc212d00-0000-4000-8000-000000000008', 'fc212000-0000-4000-8000-000000000001',
   '8 Ready Already', '01099992128',
   st_setsrid(st_makepoint(31.2500, 30.0500), 4326)::geography, 5000, 2000, 7000),
  ('fc212d00-0000-4000-8000-000000000009', 'fc212000-0000-4000-8000-000000000001',
   '9 Accepted A While Ago', '01099992129',
   st_setsrid(st_makepoint(31.2500, 30.0500), 4326)::geography, 5000, 2000, 7000),
  ('fc212d00-0000-4000-8000-00000000000a', 'fc212000-0000-4000-8000-000000000001',
   '10 One Branch With No Pin', '01099992130',
   st_setsrid(st_makepoint(31.2500, 30.0500), 4326)::geography, 9000, 2000, 11000),
  ('fc212d00-0000-4000-8000-00000000000b', 'fc212000-0000-4000-8000-000000000001',
   '11 Placed No Prep', '01099992131',
   st_setsrid(st_makepoint(31.2500, 30.0500), 4326)::geography, 5000, 2000, 7000),
  ('fc212d00-0000-4000-8000-00000000000c', 'fc212000-0000-4000-8000-000000000001',
   '12 Accepted No Prep', '01099992132',
   st_setsrid(st_makepoint(31.2500, 30.0500), 4326)::geography, 5000, 2000, 7000),
  ('fc212d00-0000-4000-8000-00000000000d', 'fc212000-0000-4000-8000-000000000001',
   '13 Nothing To Prepare', '01099992133',
   st_setsrid(st_makepoint(31.2500, 30.0500), 4326)::geography, 5000, 2000, 7000);

-- accepted_at is now() throughout: now() is the transaction's own timestamp, so
-- "five minutes ago" is exactly five minutes and the countdown below is exact.
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, fulfilment, delivery_mode,
                         status_code, items_total, prep_time_min, accepted_at,
                         ready_at, delivery_fee_step) values
  ('fc212e00-0000-4000-8000-000000000001', 'fc212d00-0000-4000-8000-000000000001',
   'fc212b00-0000-4000-8000-00000000000a', 'fc212c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 0, now(), null, 2000),
  ('fc212e00-0000-4000-8000-000000000002', 'fc212d00-0000-4000-8000-000000000002',
   'fc212b00-0000-4000-8000-00000000000a', 'fc212c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 0, now(), null, 2000),
  ('fc212e00-0000-4000-8000-000000000003', 'fc212d00-0000-4000-8000-000000000003',
   'fc212b00-0000-4000-8000-00000000000a', 'fc212c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 10, now(), null, 2000),
  ('fc212e00-0000-4000-8000-000000000004', 'fc212d00-0000-4000-8000-000000000004',
   'fc212b00-0000-4000-8000-00000000000a', 'fc212c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'delivered', 5000, 20, now(), now(), 2000),
  ('fc212e00-0000-4000-8000-000000000005', 'fc212d00-0000-4000-8000-000000000005',
   'fc212b00-0000-4000-8000-00000000000a', 'fc212c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 0, now(), null, 2000),
  ('fc212e00-0000-4000-8000-000000000006', 'fc212d00-0000-4000-8000-000000000005',
   'fc212b00-0000-4000-8000-00000000000b', 'fc212c00-0000-4000-8000-00000000000b',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 4000, 0, now(), null, 2000),
  ('fc212e00-0000-4000-8000-000000000007', 'fc212d00-0000-4000-8000-000000000006',
   'fc212b00-0000-4000-8000-00000000000a', 'fc212c00-0000-4000-8000-00000000000c',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 0, now(), null, 2000),
  ('fc212e00-0000-4000-8000-000000000008', 'fc212d00-0000-4000-8000-000000000007',
   'fc212b00-0000-4000-8000-00000000000a', 'fc212c00-0000-4000-8000-00000000000a',
   'pickup', 'pickup', null, 'accepted', 5000, 0, now(), null, 0),
  ('fc212e00-0000-4000-8000-000000000009', 'fc212d00-0000-4000-8000-000000000008',
   'fc212b00-0000-4000-8000-00000000000a', 'fc212c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'on_the_way', 5000, 20, now(), now(), 2000),
  ('fc212e00-0000-4000-8000-00000000000a', 'fc212d00-0000-4000-8000-000000000009',
   'fc212b00-0000-4000-8000-00000000000a', 'fc212c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 25,
   now() - interval '5 minutes', null, 2000),
  -- order 10: one bag on a pinned branch, one on the branch with no pin
  ('fc212e00-0000-4000-8000-00000000000b', 'fc212d00-0000-4000-8000-00000000000a',
   'fc212b00-0000-4000-8000-00000000000a', 'fc212c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 0, now(), null, 2000),
  ('fc212e00-0000-4000-8000-00000000000c', 'fc212d00-0000-4000-8000-00000000000a',
   'fc212b00-0000-4000-8000-00000000000b', 'fc212c00-0000-4000-8000-00000000000c',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 4000, 0, now(), null, 2000);

-- orders 11 to 13: what an absent preparation means, and what a real zero means.
-- prep_time_min is null on all three; needs_preparation is what separates a
-- kitchen that has not told us anything from one with nothing to do.
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, fulfilment, delivery_mode,
                         status_code, items_total, prep_time_min, accepted_at,
                         ready_at, delivery_fee_step, needs_preparation) values
  ('fc212e00-0000-4000-8000-00000000000d', 'fc212d00-0000-4000-8000-00000000000b',
   'fc212b00-0000-4000-8000-00000000000a', 'fc212c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'placed', 5000, null, null, null, 2000, true),
  ('fc212e00-0000-4000-8000-00000000000e', 'fc212d00-0000-4000-8000-00000000000c',
   'fc212b00-0000-4000-8000-00000000000a', 'fc212c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, null, now(), null, 2000, true),
  ('fc212e00-0000-4000-8000-00000000000f', 'fc212d00-0000-4000-8000-00000000000d',
   'fc212b00-0000-4000-8000-00000000000a', 'fc212c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, null, now(), null, 2000, false);

-- ===== 1 and 2: the shape, and travel =====
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"fc212000-0000-4000-8000-000000000001"}', false);
create temp table e_212a as select order_estimate('fc212d00-0000-4000-8000-000000000001') as j;
grant all on e_212a to authenticated;
select t_assert(
  (select (j ->> 'minutes')::int from e_212a) = 1,
  'an address on the branch pin has no travel, so the floor is one minute, not zero');
select t_assert(
  (select j ->> 'en' from e_212a) = 'About 1 min',
  'one minute reads "About 1 min"');
select t_assert(
  (select j ->> 'ar' from e_212a) = 'حوالي دقيقة',
  'one minute reads as one minute in Arabic, not "حوالي 1 دقيقة"');

create temp table e_212b as select order_estimate('fc212d00-0000-4000-8000-000000000002') as j;
grant all on e_212b to authenticated;
select t_assert(
  (select (j ->> 'minutes')::int from e_212b) = 4,
  'a 0.01 degree straight line at 25 km/h with the 1.3 factor is about four minutes');
select t_assert(
  (select (j ->> 'distance_km')::numeric from e_212b) between 1.10 and 1.12,
  'the distance sent is the straight line from the branch pin, in km');
select t_assert(
  (select (j ->> 'travel_min')::numeric from e_212b) between 3.4 and 3.5,
  'travel is the distance times distance_factor divided by eta_speed_kmh');
select t_assert(
  (select (j ->> 'prep_min')::numeric from e_212b) = 0,
  'a part with no preparation left contributes no preparation');
select t_assert(
  (select j ->> 'en' from e_212b) = 'About 4 min',
  'four minutes reads "About 4 min"');
select t_assert(
  (select j ->> 'ar' from e_212b) = 'حوالي 4 دقائق',
  'three to ten minutes take the Arabic plural');

-- ===== 3: preparation counts down, and ready_at ends it =====
create temp table e_212c as select order_estimate('fc212d00-0000-4000-8000-000000000009') as j;
grant all on e_212c to authenticated;
select t_assert(
  (select (j ->> 'prep_min')::numeric from e_212c) = 20,
  'twenty-five minutes of preparation, accepted five minutes ago, leaves twenty');
select t_assert(
  (select (j ->> 'minutes')::int from e_212c) = 24,
  'twenty minutes of preparation plus four of travel is about twenty-four');

create temp table e_212d as select order_estimate('fc212d00-0000-4000-8000-000000000008') as j;
grant all on e_212d to authenticated;
select t_assert(
  (select (j ->> 'prep_min')::numeric from e_212d) = 0,
  'a part with ready_at set has finished preparing, whatever the clock says');
select t_assert(
  (select (j ->> 'minutes')::int from e_212d) = 4,
  'a bag already on the road is travel only, so it is not twenty-four minutes away');

-- ===== 3b: unknown preparation is not zero preparation =====
select t_assert(
  (select order_estimate('fc212d00-0000-4000-8000-00000000000b') ->> 'minutes') is null,
  'a part at placed with no prep time answers with nothing: counting it as zero would quote travel alone for a kitchen that has not seen the order');
select t_assert(
  (select order_estimate('fc212d00-0000-4000-8000-00000000000c') ->> 'minutes') is null,
  'a part the vendor accepted with no prep time answers with nothing, for the same reason');
select t_assert(
  (select (order_estimate('fc212d00-0000-4000-8000-00000000000d') ->> 'minutes')::int) = 4,
  'a part with nothing to prepare is a real zero, so it still gets the travel estimate');

-- ===== 4: the slowest bag decides =====
create temp table e_212e as select order_estimate('fc212d00-0000-4000-8000-000000000005') as j;
grant all on e_212e to authenticated;
select t_assert(
  (select (j ->> 'minutes')::int from e_212e) = 7,
  'two vendors: the customer waits for the later kitchen (0.02 degrees, about seven), not the sum');
select t_assert(
  (select (j ->> 'distance_km')::numeric from e_212e) between 2.21 and 2.24,
  'the distance sent is the one that decided the estimate');

-- ===== 5: nothing to estimate is null, never zero =====
select t_assert(
  (select order_estimate('fc212d00-0000-4000-8000-000000000003') ->> 'minutes') is null,
  'an order with no customer pin has no estimate');
select t_assert(
  (select order_estimate('fc212d00-0000-4000-8000-000000000003') ->> 'en') is null,
  'and no sentence either, so the screen draws no row');
select t_assert(
  (select order_estimate('fc212d00-0000-4000-8000-000000000004') ->> 'minutes') is null,
  'an order whose only bag is delivered has nothing left to estimate');
select t_assert(
  (select order_estimate('fc212d00-0000-4000-8000-000000000006') ->> 'minutes') is null,
  'a branch with no pin cannot be measured, so it is not guessed at');
select t_assert(
  (select order_estimate('fc212d00-0000-4000-8000-00000000000a') ->> 'minutes') is null,
  'a two-vendor order with one unmeasurable bag answers with nothing: leaving it out could be shorter than the truth');
select t_assert(
  (select order_estimate('fc212d00-0000-4000-8000-000000000007') ->> 'minutes') is null,
  'a pickup order has no delivery to estimate');

-- ===== 6: whose order it is =====
select set_config('request.jwt.claims',
  '{"sub":"fc212000-0000-4000-8000-000000000002"}', false);
select t_assert(
  t_ms($q$select order_estimate('fc212d00-0000-4000-8000-000000000002')$q$)
    = 'order_estimate:not_your_order',
  'another customer cannot read the estimate for an order that is not theirs');
select t_assert(
  t_ms($q$select order_estimate('fc212d00-0000-4000-8000-0000000000ff')$q$)
    = 'order_estimate:order_not_found',
  'an order id that does not exist has its own code');

select set_config('request.jwt.claims',
  '{"sub":"fc212000-0000-4000-8000-000000000003"}', false);
select t_assert(
  (select (order_estimate('fc212d00-0000-4000-8000-000000000002') ->> 'minutes')::int) = 4,
  'an admin may read the estimate for any order');

-- ===== the speed setting is the switch, and it is off when it is unset =====
-- deleted as the owner of the table, because settings has no delete policy for
-- a signed-in caller (0049)
reset role;
delete from settings where key = 'eta_speed_kmh';
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"fc212000-0000-4000-8000-000000000001"}', false);
select t_assert(
  (select order_estimate('fc212d00-0000-4000-8000-000000000002') ->> 'minutes') is null,
  'with no eta_speed_kmh there is no estimate at all, not a default one');

-- put the row back. A file that leaves settings as it found it can run in any
-- order, and the suite runs every file in one session: leaving the row deleted
-- here made 220_order_estimate_arabic.sql estimate against nothing and fail
-- every sentence it asserts.
reset role;
insert into settings (key, value, description)
values ('eta_speed_kmh', '25'::jsonb, 'Speed used for the delivery time estimate')
on conflict (key) do update set value = excluded.value;

reset role;
rollback;
