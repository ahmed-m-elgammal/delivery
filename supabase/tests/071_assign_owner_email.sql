-- 0077: linking a vendor owner by email. An admin does it, everyone else is
-- refused, the address is matched case-insensitively and trimmed, and an
-- address nobody signed up with is refused with the same code the screen
-- words as "no account with this email". Rolls back; ids used by no other
-- test; the helper carries the test number and is dropped at the end.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fd900000-0000-4000-8000-000000000001'),
  ('fd900000-0000-4000-8000-000000000002'),
  ('fd900000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, email, phone) values
  ('fd900000-0000-4000-8000-000000000001', 'google', true, 'T69 Admin', 't69-admin@marketak.test', '01000000691'),
  ('fd900000-0000-4000-8000-000000000002', 'google', true, 'T69 Owner', 'T69-Owner@Marketak.test', null),
  ('fd900000-0000-4000-8000-000000000003', 'google', true, 'T69 Customer', 't69-customer@marketak.test', '01000000693');
insert into user_roles (user_id, role, status) values
  ('fd900000-0000-4000-8000-000000000001', 'admin', 'approved');

create or replace function t_fails_071(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_071(text, text) to authenticated;

create temp table t69 (k text primary key, v uuid);
grant all on t69 to authenticated;

-- a customer cannot link anyone
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd900000-0000-4000-8000-000000000003"}', false);
select t_assert(t_fails_071($q$select admin_assign_vendor_staff_by_email(gen_random_uuid(), 't69-owner@marketak.test')$q$, '42501'),
  'a customer cannot assign an owner');

-- the admin creates a draft vendor and links the owner by email alone
select set_config('request.jwt.claims', '{"sub":"fd900000-0000-4000-8000-000000000001"}', false);
insert into t69 select 'v', admin_create_vendor('restaurant', 't69-shop', '{"ar":"مطبخ","en":"T69 Kitchen"}');
select t_assert(t_fails_071($q$select admin_assign_vendor_staff_by_email((select v from t69 where k = 'v'), 'nobody@marketak.test')$q$, 'P0001'),
  'an unknown email is refused');
select t_assert(t_fails_071($q$select admin_assign_vendor_staff_by_email((select v from t69 where k = 'v'), '   ')$q$, 'P0001'),
  'a blank email is refused');
select t_assert(t_fails_071($q$select admin_assign_vendor_staff_by_email((select v from t69 where k = 'v'), 't69-owner@marketak.test', 'bogus')$q$, 'P0001'),
  'a bad staff role is refused');

-- the owner's row is stored as T69-Owner@Marketak.test: mixed case, matched anyway
select admin_assign_vendor_staff_by_email((select v from t69 where k = 'v'), '  t69-owner@MARKETAK.test ');
select t_assert((select staff_role from vendor_staff where user_id = 'fd900000-0000-4000-8000-000000000002') = 'owner',
  'assign by email sets the owner role');
select t_assert((select vendor_id from vendor_staff where user_id = 'fd900000-0000-4000-8000-000000000002') = (select v from t69 where k = 'v'),
  'and links the right vendor');

-- with an owner linked, the vendor can go live (an open branch is the other half)
select admin_set_vendor_status((select v from t69 where k = 'v'), 'active');
select t_assert((select status from vendors where id = (select v from t69 where k = 'v')) = 'active',
  'the vendor activates once it has an owner');

-- a second call on the same address is harmless
select admin_assign_vendor_staff_by_email((select v from t69 where k = 'v'), 't69-owner@marketak.test', 'staff');
select t_assert((select staff_role from vendor_staff where user_id = 'fd900000-0000-4000-8000-000000000002') = 'staff',
  'a second call sets the role it was given');

select t_assert(not has_function_privilege('anon', 'admin_assign_vendor_staff_by_email(uuid, text, text)', 'execute'),
  'anon cannot call it');

-- back to the owner role before dropping: the helper belongs to the runner
reset role;
drop function t_fails_071(text, text);
rollback;
