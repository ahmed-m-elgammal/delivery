-- 0174: the login is deleted with the account, and the profile row survives it.
-- Rolls back.
--
-- The app's order is: delete_my_account() anonymizes, then the delete-account
-- edge function removes the auth.users row with the service role. This file
-- proves the database side of that order:
--   * the foreign key that used to cascade from auth.users is gone, so deleting
--     the login is not refused by the orders that have to be kept;
--   * after the login is gone the profile row is still there as a tombstone,
--     the order still points at it, and nothing personal is left;
--   * a repeat delete_my_account() finishes instead of refusing, which is the
--     retry a phone makes when the login delete did not land;
--   * signing up again with the same phone writes a new row and neither
--     touches nor revives the old one.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
revoke update on users from authenticated;
grant update (locale) on users to authenticated;

insert into auth.users (id) values
  ('e1740000-0000-4000-8000-000000000001'),
  ('e1740000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, display_name, email, phone, profile_complete) values
  ('e1740000-0000-4000-8000-000000000001', 'google', 'Gone', 'gone@example.com', '01000000101', true),
  ('e1740000-0000-4000-8000-000000000002', 'google', 'Retry', 'retry@example.com', '01000000102', true);

insert into addresses (id, user_id, label, line, phone, location, is_default) values
  ('e1740000-0000-4000-8000-0000000000a1', 'e1740000-0000-4000-8000-000000000001',
   'Home', '12 Street 9, Arish', '01000000101',
   ST_GeogFromText('SRID=4326;POINT(33.8 31.1)'), true);
-- an order with no parts: nothing is in progress, so the delete is allowed
insert into orders (id, customer_id, address_id, address_line, address_phone,
                    address_location) values
  ('e1740000-0000-4000-8000-0000000000c1', 'e1740000-0000-4000-8000-000000000001',
   'e1740000-0000-4000-8000-0000000000a1', '12 Street 9, Arish', '01000000101',
   ST_GeogFromText('SRID=4326;POINT(33.8 31.1)'));
insert into device_tokens (user_id, fcm_token, platform) values
  ('e1740000-0000-4000-8000-000000000001', 'tok-login-1', 'android');

select t_assert(
  not exists (select 1 from pg_constraint
               where conrelid = 'users'::regclass
                 and confrelid = 'auth.users'::regclass
                 and contype = 'f'),
  'users no longer references auth.users, so the login can be deleted');

-- the app's order: anonymize first, then the function deletes the login
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"e1740000-0000-4000-8000-000000000001"}', false);
select delete_my_account();
reset role;
delete from auth.users where id = 'e1740000-0000-4000-8000-000000000001';

select t_assert(
  not exists (select 1 from auth.users where id = 'e1740000-0000-4000-8000-000000000001'),
  'the login row is gone, so the identity cannot sign in again');
select t_assert(
  (select display_name is null and email is null and phone is null
          and deleted_at is not null and not profile_complete
     from users where id = 'e1740000-0000-4000-8000-000000000001'),
  'the profile row stays as a tombstone with nothing that names the person');
select t_assert(
  (select customer_id = 'e1740000-0000-4000-8000-000000000001'
          and address_line = '12 Street 9, Arish'
     from orders where id = 'e1740000-0000-4000-8000-0000000000c1'),
  'the order still points at the tombstone and keeps the delivery it recorded');
select t_assert(
  not exists (select 1 from device_tokens where user_id = 'e1740000-0000-4000-8000-000000000001'),
  'no push token is left for the deleted account');
select t_assert(
  (select line is null and phone is null and location is null and deleted_at is not null
     from addresses where id = 'e1740000-0000-4000-8000-0000000000a1'),
  'the saved address keeps no text, no phone and no point');

-- the retry: the login delete failed, so the phone calls the function again
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"e1740000-0000-4000-8000-000000000002"}', false);
select delete_my_account();
select delete_my_account();
reset role;
select t_assert(
  (select deleted_at is not null from users where id = 'e1740000-0000-4000-8000-000000000002'),
  'a repeat delete finishes instead of refusing the retry');
select t_assert(
  exists (select 1 from auth.users where id = 'e1740000-0000-4000-8000-000000000002'),
  'the database alone never deletes the login; that is the function''s step');

-- signing up again with the same phone opens a new account
insert into auth.users (id) values ('e1740000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, display_name, email, phone, profile_complete) values
  ('e1740000-0000-4000-8000-000000000004', 'google', 'New', 'new@example.com', '01000000101', true);
select t_assert(
  (select count(*) from users where phone = '01000000101') = 1,
  'the same phone now names only the new row');
select t_assert(
  (select display_name = 'New' and deleted_at is null
     from users where id = 'e1740000-0000-4000-8000-000000000004'),
  'the new sign-up is a new account, not the old profile');
select t_assert(
  (select display_name is null and deleted_at is not null
     from users where id = 'e1740000-0000-4000-8000-000000000001'),
  'the old profile stays empty after the new sign-up');

rollback;
