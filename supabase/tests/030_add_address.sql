-- 0037: add_address. One function owns the point and the single default.
-- 0156 added the four parts of a door to the same function, so the privilege
-- lines below name the ten-argument signature.
-- Runs as the authenticated role. Rolls back.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe000000-0000-4000-8000-000000000001'),
  ('fe000000-0000-4000-8000-000000000002'),
  ('fe000000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete) values
  ('fe000000-0000-4000-8000-000000000001', 'google', true),
  ('fe000000-0000-4000-8000-000000000002', 'google', true);
-- 000...03 is a guest: an auth user with no users row

create or replace function t_ad(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_ad(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe000000-0000-4000-8000-000000000001"}', false);

create temp table made_addr (id uuid);
grant all on made_addr to authenticated;

-- the first address a customer saves is the default, even when they asked for
-- otherwise: an address with no default leaves checkout with nowhere to go
insert into made_addr select add_address('12 Nile street', '01000000001', 31.04, 31.23, 'home', false);
select t_assert((select is_default from addresses where id = (select id from made_addr)),
  'the first address becomes the default even when make_default is false');
-- the location is a geography in production and a plain point in the local
-- no-PostGIS database, so the coordinate check runs whichever exists
do $loc$
begin
  if exists (select 1 from pg_extension where extname = 'postgis') then
    perform t_assert(
      (select round(st_y(location::geometry)::numeric, 4) = 31.0400
              and round(st_x(location::geometry)::numeric, 4) = 31.2300
         from addresses where id = (select id from made_addr)),
      'the point is built from the latitude and longitude that were sent');
  else
    perform t_assert(
      (select round((location::point)[1]::numeric, 4) = 31.0400
              and round((location::point)[0]::numeric, 4) = 31.2300
         from addresses where id = (select id from made_addr)),
      'the point is built from the latitude and longitude that were sent');
  end if;
end $loc$;
select t_assert((select line from addresses where id = (select id from made_addr)) = '12 Nile street',
  'the line is kept');
select t_assert((select label from addresses where id = (select id from made_addr)) = 'home',
  'the label is kept');

-- a new default replaces the old one, in the same call
truncate made_addr;
insert into made_addr select add_address('5 Work tower', '01000000002', 30.05, 31.35, 'work', true);
select t_assert((select is_default from addresses where id = (select id from made_addr)),
  'the new address is the default');
select t_assert((select count(*) from addresses
                  where user_id = 'fe000000-0000-4000-8000-000000000001'
                    and is_default and deleted_at is null) = 1,
  'exactly one default address per customer');
select t_assert((select count(*) from addresses
                  where user_id = 'fe000000-0000-4000-8000-000000000001'
                    and is_default and line = '12 Nile street') = 0,
  'the previous default was cleared');

-- a second address that is not the default leaves the default alone
truncate made_addr;
insert into made_addr select add_address('9 Summer flat', '01000000003', 31.20, 29.95, null, false);
select t_assert(not (select is_default from addresses where id = (select id from made_addr)),
  'a non-default address stays non-default');
select t_assert((select line from addresses
                  where user_id = 'fe000000-0000-4000-8000-000000000001'
                    and is_default and deleted_at is null) = '5 Work tower',
  'the default is still the work address');

-- the text and coordinate guards
select t_assert(t_ad($q$select add_address('', '01000000001', 31.04, 31.23)$q$) = 'add_address:invalid_line',
  'an empty line is refused');
select t_assert(t_ad(format($q$select add_address(%L, '01000000001', 31.04, 31.23)$q$, repeat('x', 201))) = 'add_address:invalid_line',
  'a 201 character line is refused');
select t_assert(t_ad($q$select add_address('12 Nile street', 'call me', 31.04, 31.23)$q$) = 'add_address:invalid_phone',
  'a phone with no digits is refused');
select t_assert(t_ad($q$select add_address('12 Nile street', '123', 31.04, 31.23)$q$) = 'add_address:invalid_phone',
  'a phone too short to dial is refused');
select t_assert(t_ad($q$select add_address('12 Nile street', '+20 100 000 0001', 31.04, 31.23)$q$) = 'ok',
  'a phone with spaces and a plus is accepted');
select t_assert(t_ad(format($q$select add_address('12 Nile street', '01000000001', 31.04, 31.23, %L)$q$, repeat('x', 41))) = 'add_address:label_too_long',
  'a 41 character label is refused');
select t_assert(t_ad($q$select add_address('12 Nile street', '01000000001', 91, 31.23)$q$) = 'add_address:invalid_location',
  'a latitude past the pole is refused');
select t_assert(t_ad($q$select add_address('12 Nile street', '01000000001', 31.04, 181)$q$) = 'add_address:invalid_location',
  'a longitude past the antimeridian is refused');
select t_assert(t_ad($q$select add_address('12 Nile street', '01000000001', 0, 0)$q$) = 'add_address:invalid_location',
  'null island is refused: a device reports it before it has a fix');

-- another customer's addresses are untouched by any of this
select t_assert((select count(*) from addresses
                  where user_id = 'fe000000-0000-4000-8000-000000000002') = 0,
  'another customer still has no addresses');


-- one default per customer holds in the database, not only inside the
-- transaction: the partial unique index refuses a second one even when a
-- caller inserts directly
select t_assert(
  (select count(*) from addresses
    where user_id = 'fe000000-0000-4000-8000-000000000001' and is_default) = 1,
  'the customer has exactly one default address');
do $dup$
begin
  insert into addresses (user_id, line, phone, location, is_default)
  select user_id, 'duplicate default', phone, location, true
    from addresses
   where user_id = 'fe000000-0000-4000-8000-000000000001'
   limit 1;
  raise exception 'the index let a second default in';
exception when unique_violation then
  null; -- the index did its job
end $dup$;

-- the cap on saved addresses is a setting, and it refuses as a code the app
-- can explain rather than an unhandled exception
reset role; -- settings are written by the owner, not by a customer
update settings set value = to_jsonb(
  (select count(*) from addresses
    where user_id = 'fe000000-0000-4000-8000-000000000001' and deleted_at is null))
 where key = 'max_saved_addresses';
set role authenticated;
select t_assert(t_ad($q$select add_address('12 Nile street', '01000000001', 31.04, 31.23)$q$) = 'add_address:too_many',
  'a save past max_saved_addresses is refused with a code');
reset role;
update settings set value = '10'::jsonb where key = 'max_saved_addresses';
set role authenticated;
select t_assert(t_ad($q$select add_address('12 Nile street', '01000000001', 31.04, 31.23)$q$) = 'ok',
  'the same save goes through once the cap allows it');

-- who can call it
select set_config('request.jwt.claims', '{"sub":"fe000000-0000-4000-8000-000000000003"}', false);
select t_assert(t_ad($q$select add_address('12 Nile street', '01000000001', 31.04, 31.23)$q$) = 'add_address:profile_incomplete',
  'a guest has no profile row and cannot save an address');
select set_config('request.jwt.claims', '{}', false);
select t_assert(t_ad($q$select add_address('12 Nile street', '01000000001', 31.04, 31.23)$q$) = 'add_address:not_signed_in',
  'no session');
reset role;

select t_assert(not has_function_privilege('anon', 'add_address(text, text, double precision, double precision, text, boolean,
   text, text, text, text)', 'execute'),
  'anon cannot add an address');
select t_assert(has_function_privilege('authenticated', 'add_address(text, text, double precision, double precision, text, boolean,
   text, text, text, text)', 'execute'),
  'signed-in customers can');
rollback;
