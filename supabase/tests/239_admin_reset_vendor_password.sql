-- 0239: the trail an admin's password reset leaves, and who is allowed to write it.
--
-- What this file proves:
--   * only an approved admin can write the row: a shop owner, a shop's own staff
--     and an anonymous caller are all refused, and a refused call writes nothing;
--   * the login has to be that shop's owner, so the trail cannot be written for
--     somebody else's account, or for a shop that is not there;
--   * a real reset writes one row, with the action, the shop, the login and the
--     owner's address, and the actor is the admin who asked;
--   * nothing else moves: the shop, its login link and the login's own row are
--     exactly what they were, and the password is stored nowhere in this
--     database (it lives on the auth server);
--   * a second reset is a second row: the trail is append-only, never an edit.
--
-- Rolls back; the ids are used by no other test, and the helper carries the test
-- number and is dropped at the end.

reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fb239000-0000-4000-8000-000000000001'),
  ('fb239000-0000-4000-8000-000000000002'),
  ('fb239000-0000-4000-8000-000000000003'),
  ('fb239000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fb239000-0000-4000-8000-000000000001', 'google', true, 'T239 Admin', '01000023901', 'admin239@marketak.internal'),
  ('fb239000-0000-4000-8000-000000000002', 'google', true, 'T239 Owner', '01000023902', 'rokna@marketak.internal'),
  ('fb239000-0000-4000-8000-000000000003', 'google', true, 'T239 Staff', '01000023903', 'rokna_staff@marketak.internal'),
  ('fb239000-0000-4000-8000-000000000004', 'google', true, 'T239 Other owner', '01000023904', 'pizza@marketak.internal');
insert into user_roles (user_id, role, status) values
  ('fb239000-0000-4000-8000-000000000001', 'admin', 'approved');

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fb239100-0000-4000-8000-00000000000a', 'restaurant', 't239-rokna', '{"ar": "ركنة", "en": "T239 Rokna"}', 'active', 'platform_riders'),
  ('fb239100-0000-4000-8000-00000000000b', 'restaurant', 't239-pizza', '{"ar": "بيتزا", "en": "T239 Pizza"}', 'active', 'platform_riders');

-- shop A: an owner and one member of staff. shop B: its own owner.
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fb239100-0000-4000-8000-00000000000a', 'fb239000-0000-4000-8000-000000000002', 'owner'),
  ('fb239100-0000-4000-8000-00000000000a', 'fb239000-0000-4000-8000-000000000003', 'staff'),
  ('fb239100-0000-4000-8000-00000000000b', 'fb239000-0000-4000-8000-000000000004', 'owner');

create or replace function t_fails_239(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_239(text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- only an admin
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb239000-0000-4000-8000-000000000002');
select t_assert(t_fails_239($q$select admin_record_vendor_password_reset(
    'fb239100-0000-4000-8000-00000000000a',
    'fb239000-0000-4000-8000-000000000002')$q$, '42501'),
  'the shop owner himself cannot record a reset of his own login');
select t_assert((select count(*) from audit_log where action = 'admin_reset_vendor_password') = 0,
  'a refused owner writes no audit row');

select t_as_authenticated('fb239000-0000-4000-8000-000000000003');
select t_assert(t_fails_239($q$select admin_record_vendor_password_reset(
    'fb239100-0000-4000-8000-00000000000a',
    'fb239000-0000-4000-8000-000000000003')$q$, '42501'),
  'a member of the shop staff cannot record a reset');

select t_as_anon();
select t_assert(t_fails_239($q$select admin_record_vendor_password_reset(
    'fb239100-0000-4000-8000-00000000000a',
    'fb239000-0000-4000-8000-000000000002')$q$, '42501'),
  'a caller who is not signed in cannot record a reset');

reset role;
select t_assert(not has_function_privilege('anon', 'admin_record_vendor_password_reset(uuid, uuid)', 'execute'),
  'anon holds no execute on the record function');
select t_assert(has_function_privilege('authenticated', 'admin_record_vendor_password_reset(uuid, uuid)', 'execute'),
  'a signed-in session can call it, and is_admin decides who');
select t_assert((select count(*) from audit_log where action = 'admin_reset_vendor_password') = 0,
  'none of the refused calls left a row behind');

-- ---------------------------------------------------------------------------
-- the login has to be that shop's owner
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb239000-0000-4000-8000-000000000001');
select t_assert(t_ms($q$select admin_record_vendor_password_reset(
    'fb239100-0000-4000-8000-00000000000a',
    'fb239000-0000-4000-8000-000000000003')$q$)
  = 'vendor:not_owner', 'a member of staff who is not the owner is refused');
select t_assert(t_ms($q$select admin_record_vendor_password_reset(
    'fb239100-0000-4000-8000-00000000000a',
    'fb239000-0000-4000-8000-000000000004')$q$)
  = 'vendor:not_owner', 'the owner of a different shop is refused');
select t_assert(t_ms($q$select admin_record_vendor_password_reset(
    'fb239999-0000-4000-8000-0000000000ff',
    'fb239000-0000-4000-8000-000000000002')$q$)
  = 'vendor:not_found', 'a shop that is not there is refused');
select t_assert((select count(*) from audit_log where action = 'admin_reset_vendor_password') = 0,
  'a refused login writes no audit row either');

-- ---------------------------------------------------------------------------
-- the reset an admin records
-- ---------------------------------------------------------------------------
select admin_record_vendor_password_reset(
  'fb239100-0000-4000-8000-00000000000a',
  'fb239000-0000-4000-8000-000000000002');

select t_assert((select count(*) from audit_log where action = 'admin_reset_vendor_password') = 1,
  'one reset writes one row');
select t_assert((select table_name from audit_log where action = 'admin_reset_vendor_password')
  = 'vendors', 'the row names a table whose key is the id in row_id');
select t_assert((select row_id from audit_log where action = 'admin_reset_vendor_password')
  = 'fb239100-0000-4000-8000-00000000000a', 'the row is about the shop');
select t_assert((select actor_id from audit_log where action = 'admin_reset_vendor_password')
  = 'fb239000-0000-4000-8000-000000000001', 'the row names the admin who asked');
select t_assert((select diff ->> 'user_id' from audit_log where action = 'admin_reset_vendor_password')
  = 'fb239000-0000-4000-8000-000000000002', 'the row names the login it was set on');
select t_assert((select diff ->> 'owner_email' from audit_log where action = 'admin_reset_vendor_password')
  = 'rokna@marketak.internal', 'the row carries the address, so it reads as a person');
select t_assert((select diff ? 'password' from audit_log where action = 'admin_reset_vendor_password') = false,
  'the password is not in the trail');

-- nothing else moved
select t_assert((select name ->> 'en' from vendors where id = 'fb239100-0000-4000-8000-00000000000a')
  = 'T239 Rokna', 'the shop is not touched');
select t_assert((select status from vendors where id = 'fb239100-0000-4000-8000-00000000000a') = 'active',
  'the shop stays live through a password reset');
select t_assert((select count(*) from vendor_staff where vendor_id = 'fb239100-0000-4000-8000-00000000000a') = 2,
  'the login link is not touched');
select t_assert((select staff_role from vendor_staff
                  where vendor_id = 'fb239100-0000-4000-8000-00000000000a'
                    and user_id = 'fb239000-0000-4000-8000-000000000002') = 'owner',
  'the owner is still the owner');
select t_assert((select email from users where id = 'fb239000-0000-4000-8000-000000000002')
  = 'rokna@marketak.internal', 'the login row itself is not touched');

-- a second reset is a second row, never an edit
select admin_record_vendor_password_reset(
  'fb239100-0000-4000-8000-00000000000a',
  'fb239000-0000-4000-8000-000000000002');
select t_assert((select count(*) from audit_log where action = 'admin_reset_vendor_password') = 2,
  'every reset is its own row');

-- the helper is dropped as the owner, the way it was made: the assertions above
-- ran as the admin, and a role cannot drop what it does not own
reset role;
drop function t_fails_239(text, text);
rollback;
