-- 191: a sign-in repairs the profile row it should have had (0191).
--
-- The hole 0191 closes: 0039's trigger was AFTER INSERT only, so an auth user
-- that already existed never got a public.users row. That covers an account
-- created before 0039, and a legacy account whose identity is linked to the
-- existing auth row on a first Google sign-in, where no INSERT happens at all.
-- Every write that needs the profile then refused that account forever:
-- register_device_token answered 409 on device_tokens_user_id_fkey
-- (0002_users.sql:51), save_profile answered profile_missing, and place_order
-- refused profile_incomplete.
--
-- 0191 also makes email and password a supported provider (Ali, 15 Dec 2026),
-- so this file asserts the email case positively: an email sign-in gets its
-- profile row like a Google or an Apple one, which is what lets the first
-- admin and the first vendor owner exist at all.
--
-- What this file holds down:
--   1. the trigger fires on update, not only on insert: without that bit 0191
--      changes nothing;
--   2. a Google account with no profile row gets one at its next sign-in;
--   3. a linked identity, whose provider arrives as a list rather than a name,
--      is read as the Google customer it is instead of being skipped;
--   4. an email sign-in gets a row too, on insert and on a later sign-in, with
--      the name from the metadata when there is one and null when there is not;
--   5. the provider check accepts email and still refuses a provider nothing
--      supports;
--   6. a row that already exists is never overwritten, which is what makes a
--      second run of the migration and every later sign-in harmless;
--   7. a guest still gets nothing, on insert or on sign-in (rules-v1 section 6).
-- Rolls back.

begin;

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

-- 1. the trigger has to reach the sign-in, not only the insert
select t_assert((select count(*) from pg_trigger
                  where tgname = 'on_auth_user_created'
                    and tgrelid = 'auth.users'::regclass
                    and (tgtype & 16) <> 0) = 1,
  'on_auth_user_created fires on update, which is the row GoTrue writes on a sign-in');

-- 2. a Google account with no profile row, the state 0039 left one in
insert into auth.users (id, email, raw_app_meta_data, raw_user_meta_data) values
  ('fbb00000-0000-4000-8000-000000000001', 'linked@example.com',
   '{"provider":"google"}', '{"full_name":"Linked Customer"}');
delete from users where id = 'fbb00000-0000-4000-8000-000000000001';
select t_assert((select count(*) from users where id = 'fbb00000-0000-4000-8000-000000000001') = 0,
  'the account starts with no profile row, which is the state this migration repairs');

-- the update GoTrue sends on every sign-in. A row trigger fires on an update
-- even when the value it writes is the one already there.
update auth.users set raw_app_meta_data = raw_app_meta_data
 where id = 'fbb00000-0000-4000-8000-000000000001';
select t_assert((select count(*) from users where id = 'fbb00000-0000-4000-8000-000000000001') = 1,
  'the next sign-in creates the profile row');
select t_assert((select display_name from users where id = 'fbb00000-0000-4000-8000-000000000001') = 'Linked Customer',
  'with the name the provider gave');
select t_assert((select auth_provider from users where id = 'fbb00000-0000-4000-8000-000000000001') = 'google',
  'and the provider the account signed in with');
select t_assert((select profile_complete from users where id = 'fbb00000-0000-4000-8000-000000000001') = false,
  'the profile is not complete: the phone number is still missing');

-- 3. a linked identity: provider is empty, the providers list names google
insert into auth.users (id, email, raw_app_meta_data, raw_user_meta_data) values
  ('fbb00000-0000-4000-8000-000000000002', 'linked-list@example.com',
   '{"provider":"","providers":["email","google"]}', '{"name":"List Customer"}');
delete from users where id = 'fbb00000-0000-4000-8000-000000000002';
update auth.users set raw_app_meta_data = raw_app_meta_data
 where id = 'fbb00000-0000-4000-8000-000000000002';
select t_assert((select auth_provider from users where id = 'fbb00000-0000-4000-8000-000000000002') = 'google',
  'a linked identity is read as the google customer it is, not skipped');
select t_assert((select display_name from users where id = 'fbb00000-0000-4000-8000-000000000002') = 'List Customer',
  'and its name comes from the provider metadata');

-- 4. an email sign-in gets its profile row, which is the whole point of the
--    provider change: staff sign in to the dashboards with an email address
insert into auth.users (id, email, raw_app_meta_data, raw_user_meta_data) values
  ('fbb00000-0000-4000-8000-000000000005', 'staff@marketak.com',
   '{"provider":"email"}', '{"full_name":"Staff Person"}'),
  ('fbb00000-0000-4000-8000-000000000006', 'owner@example.com',
   '{"provider":"email"}', '{}');
select t_assert((select count(*) from users where id = 'fbb00000-0000-4000-8000-000000000005') = 1,
  'an email sign-in creates the profile row');
select t_assert((select auth_provider from users where id = 'fbb00000-0000-4000-8000-000000000005') = 'email',
  'recorded as an email account');
select t_assert((select display_name from users where id = 'fbb00000-0000-4000-8000-000000000005') = 'Staff Person',
  'with the name when the sign-up carried one');
select t_assert((select display_name from users where id = 'fbb00000-0000-4000-8000-000000000006') is null,
  'and null when it did not, rather than the address or an empty string');
select t_assert((select email from users where id = 'fbb00000-0000-4000-8000-000000000006') = 'owner@example.com',
  'the address is kept, which is how the dashboards find a staff member');
select t_assert((select profile_complete from users where id = 'fbb00000-0000-4000-8000-000000000005') = false,
  'an email profile starts incomplete like any other');

-- an email account that already existed with no row is repaired at sign-in
delete from users where id = 'fbb00000-0000-4000-8000-000000000005';
update auth.users set raw_app_meta_data = raw_app_meta_data
 where id = 'fbb00000-0000-4000-8000-000000000005';
select t_assert((select auth_provider from users where id = 'fbb00000-0000-4000-8000-000000000005') = 'email',
  'an existing email account with no row gets one at its next sign-in');

-- 5. the provider check: email in, anything unsupported out
select t_assert((select count(*) from pg_constraint
                  where conrelid = 'users'::regclass
                    and contype = 'c'
                    and pg_get_constraintdef(oid) ilike '%auth_provider%'
                    and pg_get_constraintdef(oid) ilike '%email%') = 1,
  'exactly one provider check on users, and it accepts email');
do $t$ begin
  begin
    update users set auth_provider = 'github'
     where id = 'fbb00000-0000-4000-8000-000000000001';
    raise exception 'the provider check accepted a provider nothing supports';
  exception when check_violation then
    null;
  end;
end $t$;
select t_assert((select auth_provider from users where id = 'fbb00000-0000-4000-8000-000000000001') = 'google',
  'and a refused provider leaves the row as it was');

-- 6. a row that already exists is never overwritten
update users set display_name = 'Saved Name', phone = '01000000001', profile_complete = true
 where id = 'fbb00000-0000-4000-8000-000000000001';
update auth.users set raw_user_meta_data = '{"full_name":"Provider Name"}'
 where id = 'fbb00000-0000-4000-8000-000000000001';
select t_assert((select display_name from users where id = 'fbb00000-0000-4000-8000-000000000001') = 'Saved Name',
  'a later sign-in does not overwrite the name the customer saved');
select t_assert((select phone from users where id = 'fbb00000-0000-4000-8000-000000000001') = '01000000001',
  'nor the phone number');
select t_assert((select profile_complete from users where id = 'fbb00000-0000-4000-8000-000000000001') = true,
  'nor the completion flag: the insert is on conflict do nothing');

-- 7. a guest still gets nothing, at sign-in as at insert
insert into auth.users (id, email, raw_app_meta_data, raw_user_meta_data) values
  ('fbb00000-0000-4000-8000-000000000003', null, '{"provider":"anonymous"}', '{}');
update auth.users set raw_app_meta_data = raw_app_meta_data
 where id = 'fbb00000-0000-4000-8000-000000000003';
select t_assert((select count(*) from users where id = 'fbb00000-0000-4000-8000-000000000003') = 0,
  'a guest gets no profile row on insert or on sign-in: guests browse and cannot order');

rollback;
