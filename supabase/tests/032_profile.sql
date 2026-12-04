-- 0039: the profile. A shell users row at sign-in, one answer for what is
-- missing, and one writer that is the only place profile_complete is set.
-- Rolls back.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
-- the production shape 0033 + 0039 leave behind: users is not table-writable,
-- and the profile columns have one writer
revoke update on users from authenticated;
grant update (locale) on users to authenticated;

-- the local auth stub has only id; the real table already has the metadata
-- columns the trigger reads. The add is skipped when they exist, because on the
-- managed project the CI role does not own auth.users and cannot alter it.
do $cols$ begin
  if not exists (select 1 from information_schema.columns
                  where table_schema = 'auth' and table_name = 'users'
                    and column_name = 'email') then
    alter table auth.users add column email text;
  end if;
  if not exists (select 1 from information_schema.columns
                  where table_schema = 'auth' and table_name = 'users'
                    and column_name = 'raw_app_meta_data') then
    alter table auth.users add column raw_app_meta_data jsonb;
  end if;
  if not exists (select 1 from information_schema.columns
                  where table_schema = 'auth' and table_name = 'users'
                    and column_name = 'raw_user_meta_data') then
    alter table auth.users add column raw_user_meta_data jsonb;
  end if;
end $cols$;

insert into auth.users (id, email, raw_app_meta_data, raw_user_meta_data) values
  ('fd000000-0000-4000-8000-000000000001', 'a@example.com',
   '{"provider":"google"}', '{"full_name":"Ali Max"}'),
  ('fd000000-0000-4000-8000-000000000002', null,
   '{"provider":"anonymous"}', '{}');

create or replace function t_pf(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
when others then
  -- a privilege error is not a P0001; the test needs its text too
  return 'error:' || sqlerrm;
end $f$;
grant execute on function t_pf(text) to authenticated;

-- 1. the shell row exists from sign-in, with what the provider gave
select t_assert((select count(*) from users where id = 'fd000000-0000-4000-8000-000000000001') = 1,
  'signing in creates the users row');
select t_assert((select display_name from users where id = 'fd000000-0000-4000-8000-000000000001') = 'Ali Max',
  'the name the provider gave is filled in');
select t_assert((select profile_complete from users where id = 'fd000000-0000-4000-8000-000000000001') = false,
  'a new profile is not complete: there is no phone yet');
select t_assert((select count(*) from users where id = 'fd000000-0000-4000-8000-000000000002') = 0,
  'a guest gets no users row: guests browse and cannot order');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd000000-0000-4000-8000-000000000001"}', false);


-- 1b. the trigger is idempotent: a second sign-in for a customer who already
-- has a row must not raise and must not overwrite what the customer saved.
-- Probed through a table with the same shape, because auth.users itself
-- refuses a duplicate id before the trigger can fire.
reset role;
create temp table auth_probe (
  id uuid primary key,
  email text,
  raw_app_meta_data jsonb,
  raw_user_meta_data jsonb
);
create trigger auth_probe_shell after insert on auth_probe
  for each row execute function create_user_shell();
grant all on auth_probe to authenticated;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd000000-0000-4000-8000-000000000001"}', false);
insert into auth_probe (id, email, raw_app_meta_data, raw_user_meta_data) values
  ('fd000000-0000-4000-8000-000000000001', 'a@example.com',
   '{"provider":"google"}', '{"full_name":"Someone Else"}');
select t_assert((select count(*) from users where id = 'fd000000-0000-4000-8000-000000000001') = 1,
  'a second sign-in does not create a second row');
select t_assert((select display_name from users where id = 'fd000000-0000-4000-8000-000000000001') = 'Ali Max',
  'a second sign-in does not overwrite the name the customer has');

-- 2. one answer for what is missing
select t_assert((profile_status() ->> 'name')::boolean,
  'the status says the name is there');
select t_assert(not (profile_status() ->> 'phone')::boolean,
  'the status says the phone is missing');
select t_assert(not (profile_status() ->> 'address')::boolean,
  'the status says the address is missing');
select t_assert(not (profile_status() ->> 'complete')::boolean,
  'the profile is not complete yet');

-- 3. the writer: partial, then complete, and safe to call twice
select t_assert((save_profile(null, '01000000001') ->> 'phone')::boolean,
  'saving only the phone fills only the phone');
select t_assert((select display_name from users where id = 'fd000000-0000-4000-8000-000000000001') = 'Ali Max',
  'the name is untouched by a phone-only save');
select t_assert((select profile_complete from users where id = 'fd000000-0000-4000-8000-000000000001'),
  'name plus phone makes the profile complete');
select t_assert((save_profile('Ali Max', '01000000001') ->> 'complete')::boolean,
  'calling it again is safe and keeps the profile complete');
select t_assert((select count(*) from users where id = 'fd000000-0000-4000-8000-000000000001') = 1,
  'a second save does not create a second row');

select t_assert(t_pf($q$select save_profile(null, '12')$q$) = 'save_profile:invalid_phone',
  'a phone that is not dialable is refused');
select t_assert(t_pf($q$select save_profile(repeat('a', 81), null)$q$) = 'save_profile:invalid_name',
  'a name past the technical limit is refused');

-- 4. the client cannot write the profile columns itself: one writer
select t_assert(t_pf($q$update users set display_name = 'Direct' where id = 'fd000000-0000-4000-8000-000000000001'$q$)
  like '%permission denied%',
  'a direct client write to users.display_name is refused');
select t_assert(t_pf($q$update users set profile_complete = true where id = 'fd000000-0000-4000-8000-000000000001'$q$)
  like '%permission denied%',
  'a direct client write to users.profile_complete is refused');

-- 5. the address writer needs a users row, never a complete profile: on one
-- screen the customer may save the address before the name
reset role;
update users set profile_complete = false where id = 'fd000000-0000-4000-8000-000000000001';
set role authenticated;
create temp table made_profile (id uuid);
grant all on made_profile to authenticated;
insert into made_profile select add_address('12 Nile street', '01000000001', 31.04, 31.23, 'home', true);
select t_assert((select count(*) from made_profile) = 1,
  'add_address works while the profile is still incomplete');

-- a guest can ask the status and gets an honest empty answer, not an exception
select set_config('request.jwt.claims', '{"sub":"fd000000-0000-4000-8000-000000000002"}', false);
select t_assert(not (profile_status() ->> 'complete')::boolean,
  'a guest is simply not complete');
reset role;

-- 6. the backfill: a customer who signed in before the trigger existed gets a
-- shell row from the migration, and a customer who already had one is untouched.
-- The orphan is made by deleting the row the trigger just created, because the
-- CI role does not own auth.users and so cannot disable the trigger there.
insert into auth.users (id, email, raw_app_meta_data, raw_user_meta_data) values
  ('fd000000-0000-4000-8000-000000000003', 'old@example.com',
   '{"provider":"google"}', '{"full_name":"Old Customer"}');
delete from users where id = 'fd000000-0000-4000-8000-000000000003';
select t_assert((select count(*) from users where id = 'fd000000-0000-4000-8000-000000000003') = 0,
  'a sign-in from before the trigger leaves no users row');

insert into users (id, auth_provider, display_name, email)
select u.id,
       to_jsonb(u) -> 'raw_app_meta_data' ->> 'provider',
       left(nullif(btrim(coalesce(
         to_jsonb(u) -> 'raw_user_meta_data' ->> 'full_name',
         to_jsonb(u) -> 'raw_user_meta_data' ->> 'name', '')), ''), 80),
       nullif(btrim(coalesce(to_jsonb(u) ->> 'email', '')), '')
  from auth.users u
 where (to_jsonb(u) -> 'raw_app_meta_data' ->> 'provider') in ('google', 'apple')
   and not exists (select 1 from users x where x.id = u.id)
on conflict (id) do nothing;

select t_assert((select display_name from users where id = 'fd000000-0000-4000-8000-000000000003') = 'Old Customer',
  'the backfill creates the shell row the trigger never made');
select t_assert((select display_name from users where id = 'fd000000-0000-4000-8000-000000000001') = 'Ali Max',
  'the backfill leaves a customer who already had a row alone');
select t_assert((select count(*) from users where id = 'fd000000-0000-4000-8000-000000000002') = 0,
  'the backfill does not create a row for a guest');

select t_assert(not has_function_privilege('anon', 'save_profile(text, text)', 'execute'),
  'anon cannot write a profile');
select t_assert(has_function_privilege('authenticated', 'save_profile(text, text)', 'execute'),
  'signed-in customers can');
rollback;
