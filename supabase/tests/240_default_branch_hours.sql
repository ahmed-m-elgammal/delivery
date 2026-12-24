-- 0240: a shop that is created, or switched live, always has opening hours.
--
-- What this file proves:
--   * a shop made in the console leaves with a week on its branch, seven
--     always-open days, and vendor_is_open answers true for it at once;
--   * a branch whose week was emptied gets the default week back when the shop
--     is switched live, so "Live" and "can be ordered from" say the same thing;
--   * a branch whose vendor already wrote hours keeps exactly those hours when
--     the shop goes live - nothing is overwritten;
--   * the seed helper is not a client's to call.
--
-- Rolls back; the ids are used by no other test, and the helper carries the
-- test number and is dropped at the end.

reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('f2400000-0000-4000-8000-000000000001'),
  ('f2400000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('f2400000-0000-4000-8000-000000000001', 'google', true, 'T240 Admin', '01000024001'),
  ('f2400000-0000-4000-8000-000000000002', 'google', true, 'T240 Owner', '01000024002');
insert into user_roles (user_id, role, status) values
  ('f2400000-0000-4000-8000-000000000001', 'admin', 'approved');

create or replace function t_fails_240(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_240(text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- a new shop arrives with a week, not an empty branch
-- ---------------------------------------------------------------------------
select t_as_authenticated('f2400000-0000-4000-8000-000000000001');
select admin_create_vendor('restaurant', 't240-new', '{"ar": "مطعم 240", "en": "T240 Kitchen"}');

select t_assert((select count(*) from branch_hours h
                   join vendor_branches b on b.id = h.branch_id
                   join vendors v on v.id = b.vendor_id
                  where v.slug = 't240-new') = 7,
  'a shop made in the console has all seven days on its branch');
select t_assert((select count(*) from branch_hours h
                   join vendor_branches b on b.id = h.branch_id
                   join vendors v on v.id = b.vendor_id
                  where v.slug = 't240-new'
                    and h.opens = time '00:00' and h.closes = time '00:00') = 7,
  'the default week is the always-open one every seeded shop carries');
-- vendor_is_open is the server's own rule and no client holds execute on it
-- (0034), so the answer is read as the owner here
reset role;
select t_assert(vendor_is_open((select id from vendors where slug = 't240-new')),
  'the new branch is open, so the shop is not invisible while the console calls it Live');
select t_as_authenticated('f2400000-0000-4000-8000-000000000001');

-- ---------------------------------------------------------------------------
-- going live fills an empty branch and never overwrites a written week
-- ---------------------------------------------------------------------------
-- the two shops below are planted as the owner: vendors, branches and staff
-- are not a signed-in session's to insert, only the admin functions are
reset role;
-- shop A: a branch whose week was emptied (what the Hours page used to do)
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('f2401000-0000-4000-8000-00000000000a', 'restaurant', 't240-empty',
   '{"ar": "مطعم فاضي", "en": "T240 Empty"}', 'draft', 'platform_riders');
insert into vendor_branches (id, vendor_id, name) values
  ('f2402000-0000-4000-8000-00000000000a', 'f2401000-0000-4000-8000-00000000000a', 'Arish');
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('f2401000-0000-4000-8000-00000000000a', 'f2400000-0000-4000-8000-000000000002', 'owner');

-- shop B: the vendor wrote its own week (Monday only, 09:00 to 23:00)
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('f2401000-0000-4000-8000-00000000000b', 'restaurant', 't240-kept',
   '{"ar": "مطعم بساعات", "en": "T240 Kept"}', 'draft', 'platform_riders');
insert into vendor_branches (id, vendor_id, name) values
  ('f2402000-0000-4000-8000-00000000000b', 'f2401000-0000-4000-8000-00000000000b', 'Arish');
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('f2401000-0000-4000-8000-00000000000b', 'f2400000-0000-4000-8000-000000000002', 'owner');
insert into branch_hours (branch_id, weekday, opens, closes) values
  ('f2402000-0000-4000-8000-00000000000b', 1, time '09:00', time '23:00');

select t_as_authenticated('f2400000-0000-4000-8000-000000000001');
select admin_set_vendor_status('f2401000-0000-4000-8000-00000000000a', 'active');
select t_assert((select count(*) from branch_hours where branch_id = 'f2402000-0000-4000-8000-00000000000a') = 7,
  'a branch with no week gets the default week when the shop goes live');
reset role;
select t_assert(vendor_is_open('f2401000-0000-4000-8000-00000000000a'),
  'and it is open from that moment, so Live and orderable agree');
select t_as_authenticated('f2400000-0000-4000-8000-000000000001');

select admin_set_vendor_status('f2401000-0000-4000-8000-00000000000b', 'active');
select t_assert((select count(*) from branch_hours where branch_id = 'f2402000-0000-4000-8000-00000000000b') = 1,
  'a week the vendor wrote is not added to');
select t_assert((select opens = time '09:00' and closes = time '23:00'
                   from branch_hours where branch_id = 'f2402000-0000-4000-8000-00000000000b' and weekday = 1),
  'and the hours it wrote are the ones still there');

-- a shop suspended and made live again is not given a second week
select admin_set_vendor_status('f2401000-0000-4000-8000-00000000000b', 'suspended');
select admin_set_vendor_status('f2401000-0000-4000-8000-00000000000b', 'active');
select t_assert((select count(*) from branch_hours where branch_id = 'f2402000-0000-4000-8000-00000000000b') = 1,
  'going live twice writes nothing the second time');

-- the helper itself never doubles a branch up. Read as the owner: execute is
-- revoked from authenticated, which the grants section below pins, so the call
-- that measures it cannot be made as the signed-in session.
reset role;
select t_assert(seed_branch_hours('f2402000-0000-4000-8000-00000000000b') = 0,
  'the seed helper writes nothing into a branch that has hours');
select t_assert((select count(*) from branch_hours where branch_id = 'f2402000-0000-4000-8000-00000000000b') = 1,
  'and leaves the one row it found');
select t_as_authenticated('f2400000-0000-4000-8000-000000000001');

-- ---------------------------------------------------------------------------
-- grants: the helper is nobody's to call
-- ---------------------------------------------------------------------------
reset role;
select t_assert(not has_function_privilege('anon', 'seed_branch_hours(uuid)', 'execute'),
  'anon cannot seed a branch');
select t_assert(not has_function_privilege('authenticated', 'seed_branch_hours(uuid)', 'execute'),
  'nor can a signed-in session: the admin functions call it, clients do not');
select t_as_authenticated('f2400000-0000-4000-8000-000000000002');
select t_assert(t_fails_240($q$select seed_branch_hours('f2402000-0000-4000-8000-00000000000b')$q$, '42501'),
  'a vendor owner calling it is refused');

-- the helper was created by the owner, so only the owner can drop it
reset role;
drop function t_fails_240(text, text);
rollback;
