-- 0236: the estimate answers nothing past the ceiling, and the ceiling is a setting.
--
-- What is asserted, in this order:
--   1. an ordinary delivery is unchanged: the same number and the same sentence
--      it had before the ceiling existed.
--   2. a pair nobody could serve answers with nothing at all - minutes, en and ar
--      null - which is the shape 0220 already uses for an unmeasurable order, and
--      the shape the tracking screen draws no row for.
--   3. the ceiling is the number in the setting, moved through update_settings as
--      an admin, so every value below is one an admin can actually save: raise it
--      and the far pair answers again; lower it to its legal floor of 30 and a
--      roughly 45 minute order goes silent while a roughly 20 minute one still
--      answers.
--   4. the boundary is "past it", not "at it": a ceiling equal to the minutes
--      still answers.
--   5. the seed covers a kitchen at its own legal maximum. branch_prep_time_max
--      (0051) lets a branch set 120 minutes of preparation, so at the seeded 240
--      a branch at 120 minutes and 5 km away still answers, and the same branch
--      60 km away does not - the ceiling is on the whole number the customer
--      reads, not on the drive alone.
--   6. no ceiling row at all means no ceiling, so a database that never ran the
--      seed answers as it always did.
-- Self-contained: ids use the fc236 prefix, settings are pinned here and left as
-- they were found, and it rolls back.
--
-- The geometry is latitude-only, the same way 220 does it: one hundredth of a
-- degree north is about 1.11 km and 4 minutes of travel at 25 km/h with the 1.3
-- factor, 0.045 degrees is about 5 km and 16 minutes, 0.54 degrees is about 60 km
-- and 187 minutes, and the far address on 32.5000 is about 273 km away, which is
-- the Cairo-to-Arish pair this exists for.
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

-- the three settings this reads, pinned here so the arithmetic below is the
-- test's and not whatever the seed becomes. Inserted rather than updated, so the
-- file does not depend on another file having left the rows in place.
insert into settings (key, value, description) values
  ('eta_speed_kmh', '25'::jsonb, 'Speed used for the delivery time estimate'),
  ('distance_factor', '1.3'::jsonb, 'Straight-line distance multiplier'),
  ('eta_max_minutes', '240'::jsonb, 'Longest delivery the tracking screen will estimate')
on conflict (key) do update set value = excluded.value;

-- 1 the customer, 3 an admin
insert into auth.users (id) values
  ('fc236000-0000-4000-8000-000000000001'),
  ('fc236000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc236000-0000-4000-8000-000000000001', 'google', true, 'Customer 236', '01000002361'),
  ('fc236000-0000-4000-8000-000000000003', 'google', true, 'Admin 236', '01000002363');
insert into user_roles (user_id, role, status) values
  ('fc236000-0000-4000-8000-000000000003', 'admin', 'approved');

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fc236b00-0000-4000-8000-00000000000a', 'restaurant', 'ceiling-236',
   '{"ar": "أ", "en": "Vendor 236"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, location) values
  ('fc236c00-0000-4000-8000-00000000000a', 'fc236b00-0000-4000-8000-00000000000a',
   'Main', '9 Road 236', array['0222222236'],
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography);

-- o1 a near delivery, one hundredth of a degree north: about 4 minutes
-- o2 a far one, the Cairo-to-Arish kind of pair: about 854 minutes
-- o3 twenty minutes of preparation at the branch pin
-- o4 thirty minutes of preparation 5 km out: about 46 minutes
-- o5 thirty minutes of preparation at the pin: exactly 30
-- o6 a branch at the legal maximum of 120 minutes of preparation, 5 km out
-- o7 the same 120 minutes of preparation, 60 km out
insert into orders (id, customer_id, address_line, address_phone, address_location,
                    items_total, delivery_fee_total, total_payable) values
  ('fc236d00-0000-4000-8000-000000000001', 'fc236000-0000-4000-8000-000000000001',
   '1 One Step North', '01099992361',
   st_setsrid(st_makepoint(31.2500, 30.0500), 4326)::geography, 5000, 2000, 7000),
  ('fc236d00-0000-4000-8000-000000000002', 'fc236000-0000-4000-8000-000000000001',
   '2 Far', '01099992362',
   st_setsrid(st_makepoint(31.2500, 32.5000), 4326)::geography, 5000, 2000, 7000),
  ('fc236d00-0000-4000-8000-000000000003', 'fc236000-0000-4000-8000-000000000001',
   '3 Twenty Minutes', '01099992363',
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography, 5000, 2000, 7000),
  ('fc236d00-0000-4000-8000-000000000004', 'fc236000-0000-4000-8000-000000000001',
   '4 Forty Six Minutes', '01099992364',
   st_setsrid(st_makepoint(31.2500, 30.0850), 4326)::geography, 5000, 2000, 7000),
  ('fc236d00-0000-4000-8000-000000000005', 'fc236000-0000-4000-8000-000000000001',
   '5 Exactly Thirty', '01099992365',
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography, 5000, 2000, 7000),
  ('fc236d00-0000-4000-8000-000000000006', 'fc236000-0000-4000-8000-000000000001',
   '6 Max Prep Five Km', '01099992366',
   st_setsrid(st_makepoint(31.2500, 30.0850), 4326)::geography, 5000, 2000, 7000),
  ('fc236d00-0000-4000-8000-000000000007', 'fc236000-0000-4000-8000-000000000001',
   '7 Max Prep Sixty Km', '01099992367',
   st_setsrid(st_makepoint(31.2500, 30.5800), 4326)::geography, 5000, 2000, 7000);

-- accepted_at is now(), the transaction's own timestamp, so nothing counts down
-- and every number below is the preparation as written plus the travel.
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, fulfilment, delivery_mode,
                         status_code, items_total, prep_time_min, accepted_at,
                         ready_at, delivery_fee_step) values
  ('fc236e00-0000-4000-8000-000000000001', 'fc236d00-0000-4000-8000-000000000001',
   'fc236b00-0000-4000-8000-00000000000a', 'fc236c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 0, now(), null, 2000),
  ('fc236e00-0000-4000-8000-000000000002', 'fc236d00-0000-4000-8000-000000000002',
   'fc236b00-0000-4000-8000-00000000000a', 'fc236c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 0, now(), null, 2000),
  ('fc236e00-0000-4000-8000-000000000003', 'fc236d00-0000-4000-8000-000000000003',
   'fc236b00-0000-4000-8000-00000000000a', 'fc236c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 20, now(), null, 2000),
  ('fc236e00-0000-4000-8000-000000000004', 'fc236d00-0000-4000-8000-000000000004',
   'fc236b00-0000-4000-8000-00000000000a', 'fc236c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 30, now(), null, 2000),
  ('fc236e00-0000-4000-8000-000000000005', 'fc236d00-0000-4000-8000-000000000005',
   'fc236b00-0000-4000-8000-00000000000a', 'fc236c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 30, now(), null, 2000),
  ('fc236e00-0000-4000-8000-000000000006', 'fc236d00-0000-4000-8000-000000000006',
   'fc236b00-0000-4000-8000-00000000000a', 'fc236c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 120, now(), null, 2000),
  ('fc236e00-0000-4000-8000-000000000007', 'fc236d00-0000-4000-8000-000000000007',
   'fc236b00-0000-4000-8000-00000000000a', 'fc236c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'delivery', 'platform_riders', 'accepted', 5000, 120, now(), null, 2000);

set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"fc236000-0000-4000-8000-000000000001"}', false);

-- ===== 1: an ordinary delivery is unchanged =====
create temp table e_236a as select order_estimate('fc236d00-0000-4000-8000-000000000001') as j;
grant all on e_236a to authenticated;
select t_assert(
  (select (j ->> 'minutes')::int from e_236a) = 4,
  'a near delivery is still four minutes: the ceiling changes no ordinary answer');
select t_assert(
  (select j ->> 'en' from e_236a) = 'About 4 min',
  'and it still reads About 4 min');

-- ===== 2: past the ceiling there is nothing at all =====
create temp table e_236b as select order_estimate('fc236d00-0000-4000-8000-000000000002') as j;
grant all on e_236b to authenticated;
select t_assert(
  (select (j ->> 'minutes') is null from e_236b),
  'a pair nobody could serve answers no minutes');
select t_assert(
  (select (j ->> 'en') is null and (j ->> 'ar') is null from e_236b),
  'and no sentence in either language, which is the shape the screen draws no row for');
select t_assert(
  (select j = jsonb_build_object('minutes', null, 'en', null, 'ar', null) from e_236b),
  'the answer is the same object 0220 returns for an unmeasurable order, not a second shape');

-- ===== 3: the ceiling is the setting, moved by an admin =====
-- 1000 and 30 are both values update_settings accepts: 30 is the legal floor.
select set_config('request.jwt.claims',
  '{"sub":"fc236000-0000-4000-8000-000000000003"}', false);
select t_assert(
  (select update_settings('{"eta_max_minutes": 1000}'::jsonb)) = 1,
  'an admin raises the ceiling through update_settings, which is the only way it moves');
select set_config('request.jwt.claims',
  '{"sub":"fc236000-0000-4000-8000-000000000001"}', false);
create temp table e_236c as select order_estimate('fc236d00-0000-4000-8000-000000000002') as j;
grant all on e_236c to authenticated;
select t_assert(
  (select (j ->> 'minutes')::int > 800 from e_236c),
  'raise the ceiling and the far pair answers again, with the number it always had');
select t_assert(
  (select (j ->> 'distance_km')::numeric > 270 from e_236c),
  'the far pair is about 273 km of straight line, which is the Cairo-to-Arish case');

select set_config('request.jwt.claims',
  '{"sub":"fc236000-0000-4000-8000-000000000003"}', false);
select t_assert(
  (select update_settings('{"eta_max_minutes": 30}'::jsonb)) = 1,
  'and lowers it to the legal floor of 30, still through update_settings');
select set_config('request.jwt.claims',
  '{"sub":"fc236000-0000-4000-8000-000000000001"}', false);
select t_assert(
  (select (order_estimate('fc236d00-0000-4000-8000-000000000004') ->> 'minutes') is null),
  'at a ceiling of 30 a roughly 45 minute order goes silent');
select t_assert(
  (select (order_estimate('fc236d00-0000-4000-8000-000000000003') ->> 'minutes')::int = 20),
  'while a roughly 20 minute one still answers');

-- ===== 4: the boundary is past the ceiling, not at it =====
select t_assert(
  (select (order_estimate('fc236d00-0000-4000-8000-000000000005') ->> 'minutes')::int = 30),
  'a ceiling equal to the minutes still answers: the row goes at thirty plus one, not at thirty');

-- ===== 5: the seed covers a kitchen at its own legal maximum =====
select set_config('request.jwt.claims',
  '{"sub":"fc236000-0000-4000-8000-000000000003"}', false);
select t_assert(
  (select update_settings('{"eta_max_minutes": 240}'::jsonb)) = 1,
  'the admin puts the ceiling back to the seeded 240');
select set_config('request.jwt.claims',
  '{"sub":"fc236000-0000-4000-8000-000000000001"}', false);
select t_assert(
  (select (order_estimate('fc236d00-0000-4000-8000-000000000006') ->> 'minutes')::int = 136),
  'a branch at the 120 minute legal maximum of preparation, 5 km away, still answers at the seed');
select t_assert(
  (select (order_estimate('fc236d00-0000-4000-8000-000000000007') ->> 'minutes') is null),
  'the same branch 60 km away does not: the ceiling is on the whole number, not on the drive alone');

-- ===== 6: no ceiling row at all means no ceiling =====
reset role;
delete from settings where key = 'eta_max_minutes';
set role authenticated;
select t_assert(
  (select (order_estimate('fc236d00-0000-4000-8000-000000000002') ->> 'minutes')::int > 800),
  'with no ceiling row the function answers as it did before 0236');

-- leave the settings as they were found
reset role;
insert into settings (key, value, description)
values ('eta_max_minutes', '240'::jsonb, 'Longest delivery the tracking screen will estimate')
on conflict (key) do update set value = excluded.value;

reset role;
rollback;
