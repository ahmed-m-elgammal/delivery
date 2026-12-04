-- 0055: admin vendor management. Admin creates, edits, assigns staff, approves
-- and suspends; everyone else is refused. Rolls back; fixed ids used by no
-- other test. Helper name carries the test number and is dropped at the end.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fd800000-0000-4000-8000-000000000001'),
  ('fd800000-0000-4000-8000-000000000002'),
  ('fd800000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fd800000-0000-4000-8000-000000000001', 'google', true, 'T48 Admin', '01000000481'),
  ('fd800000-0000-4000-8000-000000000002', 'google', true, 'T48 Owner', '01000000482'),
  ('fd800000-0000-4000-8000-000000000003', 'google', true, 'T48 Customer', '01000000483');
insert into user_roles (user_id, role, status) values
  ('fd800000-0000-4000-8000-000000000001', 'admin', 'approved');

create or replace function t_fails_048(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_048(text, text) to authenticated;

create temp table t48 (k text primary key, v uuid);
grant all on t48 to authenticated;

-- a customer is refused everywhere
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd800000-0000-4000-8000-000000000003"}', false);
select t_assert(t_fails_048($q$select admin_create_vendor('restaurant', 't48-shop', '{"ar":"أ","en":"A"}')$q$, '42501'),
  'a customer cannot create a vendor');
select t_assert(t_fails_048($q$select admin_vendors_list()$q$, '42501'), 'a customer cannot list vendors');
select t_assert(t_fails_048($q$select admin_set_vendor_status(gen_random_uuid(), 'active')$q$, '42501'),
  'a customer cannot set status');

-- the admin creates a draft vendor with one branch
select set_config('request.jwt.claims', '{"sub":"fd800000-0000-4000-8000-000000000001"}', false);
insert into t48 select 'v', admin_create_vendor('restaurant', 't48-shop', '{"ar":"مطبخ","en":"T48 Kitchen"}');
select t_assert((select status from vendors where id = (select v from t48 where k = 'v')) = 'draft',
  'a new vendor starts as draft');
select t_assert((select count(*) from vendor_branches where vendor_id = (select v from t48 where k = 'v')) = 1,
  'it gets one branch');
select t_assert(t_fails_048($q$select admin_create_vendor('restaurant', 't48-shop', '{"ar":"أ","en":"A"}')$q$, 'P0001'),
  'a taken slug is refused');
select t_assert(t_fails_048($q$select admin_create_vendor('restaurant', 'Bad Slug', '{"ar":"أ","en":"A"}')$q$, 'P0001'),
  'a bad slug is refused');
select t_assert(t_fails_048($q$select admin_create_vendor('restaurant', 't48-two', '{"ar":"أ"}')$q$, 'P0001'),
  'a name without English is refused');

-- cannot go live without staff
select t_assert(t_fails_048($q$select admin_set_vendor_status((select v from t48 where k = 'v'), 'active')$q$, 'P0001'),
  'no staff, no activation');
select t_assert(t_fails_048($q$select admin_set_vendor_status((select v from t48 where k = 'v'), 'bogus')$q$, 'P0001'),
  'a bad status is refused');

select admin_assign_vendor_staff((select v from t48 where k = 'v'), 'fd800000-0000-4000-8000-000000000002');
select t_assert(t_fails_048($q$select admin_assign_vendor_staff((select v from t48 where k = 'v'), gen_random_uuid())$q$, 'P0001'),
  'an unknown user is refused');
select t_assert(t_fails_048($q$select admin_assign_vendor_staff_by_phone((select v from t48 where k = 'v'), '01000000000')$q$, 'P0001'),
  'an unknown phone is refused');
select admin_assign_vendor_staff_by_phone((select v from t48 where k = 'v'), '01000000482', 'staff');
select t_assert((select staff_role from vendor_staff where user_id = 'fd800000-0000-4000-8000-000000000002') = 'staff',
  'assign by phone sets the role');
select admin_assign_vendor_staff((select v from t48 where k = 'v'), 'fd800000-0000-4000-8000-000000000002', 'owner');
select admin_update_vendor((select v from t48 where k = 'v'), '{"ar":"مطبخ٢","en":"T48 Kitchen 2"}', 'own_riders', true, 12.5);
select t_assert((select name->>'en' = 'T48 Kitchen 2' and delivery_mode = 'own_riders' and supports_pickup
                   and commission_pct_override = 12.5 from vendors where id = (select v from t48 where k = 'v')),
  'update changes the given fields');
select t_assert(t_fails_048($q$select admin_update_vendor((select v from t48 where k = 'v'), null, null, null, 150)$q$, 'P0001'),
  'commission over 100 is refused');
select t_assert(t_fails_048($q$select admin_update_vendor(gen_random_uuid(), '{"ar":"أ","en":"A"}')$q$, 'P0001'),
  'an unknown vendor is refused');

select admin_set_vendor_status((select v from t48 where k = 'v'), 'active');
select t_assert((select status from vendors where id = (select v from t48 where k = 'v')) = 'active', 'activated');
select t_assert((select staff_count from jsonb_to_recordset(admin_vendors_list()) as x(id uuid, staff_count int)
                  where id = (select v from t48 where k = 'v')) = 1, 'the list counts the staff');
select admin_set_vendor_status((select v from t48 where k = 'v'), 'suspended');
select t_assert((select status from vendors where id = (select v from t48 where k = 'v')) = 'suspended', 'suspended');

-- the owner cannot manage vendors
select set_config('request.jwt.claims', '{"sub":"fd800000-0000-4000-8000-000000000002"}', false);
select t_assert(t_fails_048($q$select admin_set_vendor_status((select v from t48 where k = 'v'), 'active')$q$, '42501'),
  'the vendor owner cannot activate itself');
select t_assert(not has_function_privilege('anon', 'admin_create_vendor(text, text, jsonb, text, text)', 'execute'),
  'anon cannot call it');

reset role;
drop function t_fails_048(text, text);
rollback;
