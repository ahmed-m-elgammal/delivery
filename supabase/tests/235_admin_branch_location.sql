-- 0235: an admin sets a branch's map point, and nobody else can.
--
-- The point is the one thing on vendor_branches that no screen could write:
-- 0051 gives a vendor its name, address, phones and prep time, and stops there.
-- This test covers the write, the read the screen uses, the refusals, and the
-- two states that are easy to get wrong - clearing a point, and a point that is
-- not a point. Rolls back; the ids are used by no other test, and the helper
-- carries the test number and is dropped at the end.

reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fb235000-0000-4000-8000-000000000001'),
  ('fb235000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fb235000-0000-4000-8000-000000000001', 'google', true, 'T235 Admin', '01000023501'),
  ('fb235000-0000-4000-8000-000000000002', 'google', true, 'T235 Owner', '01000023502');
insert into user_roles (user_id, role, status) values
  ('fb235000-0000-4000-8000-000000000001', 'admin', 'approved');

insert into vendors (id, type_code, slug, name, status) values
  ('fb235100-0000-4000-8000-00000000000a', 'restaurant', 't235-shop',
   '{"ar": "مطبخ", "en": "T235 Kitchen"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, prep_time_min) values
  ('fb235200-0000-4000-8000-00000000000a', 'fb235100-0000-4000-8000-00000000000a', 'Arish', 'El Arish', 20);

create or replace function t_fails_235(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_235(text, text) to authenticated;

-- a signed-in customer is refused, and cannot even read the branches
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb235000-0000-4000-8000-000000000002"}', false);
select t_assert(t_fails_235($q$select admin_set_branch_location(
    'fb235200-0000-4000-8000-00000000000a', 31.1316, 33.7984)$q$, '42501'),
  'a vendor owner cannot set a branch point');
select t_assert(t_fails_235($q$select admin_vendor_branches('fb235100-0000-4000-8000-00000000000a')$q$, '42501'),
  'a vendor owner cannot list branches from the admin function');

-- the admin sets the point
select set_config('request.jwt.claims', '{"sub":"fb235000-0000-4000-8000-000000000001"}', false);
select t_assert((select admin_set_branch_location('fb235200-0000-4000-8000-00000000000a', 31.1316, 33.7984)
                 ->> 'lat')::numeric = 31.1316,
  'the call answers with the point it stored');
select t_assert((select round(st_y(location::geometry)::numeric, 4) from vendor_branches
                  where id = 'fb235200-0000-4000-8000-00000000000a') = 31.1316,
  'the latitude lands in the latitude slot');
select t_assert((select round(st_x(location::geometry)::numeric, 4) from vendor_branches
                  where id = 'fb235200-0000-4000-8000-00000000000a') = 33.7984,
  'the longitude lands in the longitude slot, not the other way round');
select t_assert((select st_srid(location::geometry) from vendor_branches
                  where id = 'fb235200-0000-4000-8000-00000000000a') = 4326,
  'the point is WGS84 like every other point in the database');

-- the screen's read: one row per branch, with the point as two numbers
select t_assert((select jsonb_array_length(admin_vendor_branches('fb235100-0000-4000-8000-00000000000a'))) = 1,
  'the read answers one object per branch');
select t_assert((select (admin_vendor_branches('fb235100-0000-4000-8000-00000000000a') -> 0 ->> 'lat')::numeric = 31.1316),
  'the read carries the latitude');
select t_assert((select (admin_vendor_branches('fb235100-0000-4000-8000-00000000000a') -> 0 ->> 'lon')::numeric = 33.7984),
  'the read carries the longitude');
select t_assert((select admin_vendor_branches('fb235100-0000-4000-8000-00000000000a') -> 0 ->> 'name') = 'Arish',
  'the read carries the branch name the screen labels it with');

-- what is not a point is refused, and the stored point stays as it was
select t_assert(t_fails_235($q$select admin_set_branch_location(
    'fb235200-0000-4000-8000-00000000000a', 91, 33.7984)$q$, 'P0001'),
  'a latitude past the pole is refused');
select t_assert(t_fails_235($q$select admin_set_branch_location(
    'fb235200-0000-4000-8000-00000000000a', 31.1316, 181)$q$, 'P0001'),
  'a longitude past the antimeridian is refused');
select t_assert(t_fails_235($q$select admin_set_branch_location(
    'fb235200-0000-4000-8000-00000000000a', 'NaN'::double precision, 33.7984)$q$, 'P0001'),
  'NaN is refused');
select t_assert(t_fails_235($q$select admin_set_branch_location(
    'fb235200-0000-4000-8000-00000000000a', 0, 0)$q$, 'P0001'),
  'the null island a device reports before it has a fix is refused');
select t_assert(t_fails_235($q$select admin_set_branch_location(
    'fb235200-0000-4000-8000-00000000000a', 31.1316)$q$, 'P0001'),
  'half a point is refused rather than stored as a longitude at the equator');
select t_assert(t_fails_235($q$select admin_set_branch_location(
    'fb235200-0000-4000-8000-00000000000a', null, 33.7984)$q$, 'P0001'),
  'a longitude with no latitude is refused the same way');
select t_assert((select round(st_y(location::geometry)::numeric, 4) from vendor_branches
                  where id = 'fb235200-0000-4000-8000-00000000000a') = 31.1316,
  'every refused call left the stored point alone');
select t_assert(t_fails_235($q$select admin_set_branch_location(
    'fb235200-0000-4000-8000-0000000000ff', 31.1316, 33.7984)$q$, 'P0001'),
  'a branch that does not exist is refused');
select t_assert(t_fails_235($q$select admin_vendor_branches('fb235100-0000-4000-8000-0000000000ff')$q$, 'P0001'),
  'a vendor that does not exist is refused by the read');

-- both null clears it: a branch with no point is a real state, not a zero
select t_assert((select admin_set_branch_location('fb235200-0000-4000-8000-00000000000a', null, null)
                 -> 'lat') = 'null'::jsonb,
  'clearing answers with no point');
select t_assert((select location is null from vendor_branches
                  where id = 'fb235200-0000-4000-8000-00000000000a'),
  'clearing stores no point at all');
select t_assert((select admin_vendor_branches('fb235100-0000-4000-8000-00000000000a') -> 0 ->> 'lat') is null,
  'the read answers no point for a branch that has none');

-- anon cannot call either function
reset role;
select t_assert(not has_function_privilege('anon', 'admin_set_branch_location(uuid, double precision, double precision)', 'execute'),
  'anon cannot set a branch point');
select t_assert(not has_function_privilege('anon', 'admin_vendor_branches(uuid)', 'execute'),
  'anon cannot read branches from the admin function');
select t_assert(has_function_privilege('authenticated', 'admin_set_branch_location(uuid, double precision, double precision)', 'execute'),
  'a signed-in session can, and is_admin decides who');
select t_assert(has_function_privilege('authenticated', 'admin_vendor_branches(uuid)', 'execute'),
  'a signed-in session can read, and is_admin decides who');

drop function t_fails_235(text, text);
rollback;
