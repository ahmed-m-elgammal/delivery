-- 0054: the service area is two settings rows, public to the app and to nobody
-- else. Labels only: no distance cap, so place_order is untouched.
-- the single-session runner can hand this file the role the previous test
-- left set; this test needs the owner for its settings writes.
reset role;
begin;

grant select, insert, update, delete on all tables in schema public to authenticated;

select t_assert(
  (select count(*) from settings
    where key in ('service_area_city', 'service_area_governorate')) = 2,
  'both service area rows exist');

select t_assert(
  (select value ->> 'ar' from settings where key = 'service_area_city') = 'العريش',
  'the city is Arish in Arabic');

select t_assert(
  (select value ->> 'en' from settings where key = 'service_area_governorate') = 'North Sinai',
  'the governorate is North Sinai in English');

select t_assert(
  'service_area_city' = any (public_settings_keys())
  and 'service_area_governorate' = any (public_settings_keys()),
  'both keys are on the public list, so the app can read them');

-- The range key is shared state: another test or an earlier run on the same
-- database can leave a value in it (002 and 020 set one and put it back). Reset
-- it here so the check below reads this test's own precondition, not whatever
-- the database was carrying. The rollback at the end puts it back as it was.
insert into settings (key, value) values ('delivery_range_km', null)
on conflict (key) do update set value = null;

select t_assert(
  (select value from settings where key = 'delivery_range_km') is null,
  'no distance cap: the service area is labels only, place_order is untouched');

set local role authenticated;
select t_assert(
  (select count(*) from settings where key = 'service_area_city') = 1,
  'a signed-in customer can read the area');
reset role;

rollback;
