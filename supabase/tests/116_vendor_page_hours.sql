-- 116: the vendor page's hours read.
--
-- What is checked: the week comes back as Cairo wall-clock strings in menu
-- order, a split shift keeps both rows, a closure covering now comes back with
-- the moment it ends so the page can name it, an inactive branch and a draft
-- vendor's branch are not readable this way, and the customer roles can call it
-- while nobody else can.
-- Authenticated role, rolls back, no temp tables.
reset role;
begin;

grant select, insert, update, delete on all tables in schema public to authenticated;

insert into vendors (id, type_code, slug, name, status) values
  ('f1630000-0000-4000-8000-000000000001', 'restaurant', 'h163-live', '{"ar": "مفتوح", "en": "Live"}', 'active'),
  ('f1630000-0000-4000-8000-000000000002', 'restaurant', 'h163-draft', '{"ar": "مسودة", "en": "Draft"}', 'draft');

insert into vendor_branches (id, vendor_id, name, name_i18n, is_active, created_at) values
  ('f163b000-0000-4000-8000-000000000001', 'f1630000-0000-4000-8000-000000000001',
   'main', '{"ar": "الفرع", "en": "Main"}', true, now() - interval '2 days'),
  ('f163b000-0000-4000-8000-000000000002', 'f1630000-0000-4000-8000-000000000001',
   'old', '{"ar": "قديم", "en": "Old"}', false, now() - interval '3 days'),
  ('f163b000-0000-4000-8000-000000000003', 'f1630000-0000-4000-8000-000000000002',
   'main', '{"ar": "مسودة", "en": "Draft"}', true, now() - interval '2 days');

-- Sunday 09:00-14:00 and 17:00-23:00 (a split shift), Monday 20:00-02:00
-- (after midnight)
insert into branch_hours (branch_id, weekday, opens, closes) values
  ('f163b000-0000-4000-8000-000000000001', 0, '09:00', '14:00'),
  ('f163b000-0000-4000-8000-000000000001', 0, '17:00', '23:00'),
  ('f163b000-0000-4000-8000-000000000001', 1, '20:00', '02:00'),
  ('f163b000-0000-4000-8000-000000000002', 0, '09:00', '14:00'),
  ('f163b000-0000-4000-8000-000000000003', 0, '09:00', '14:00');

-- a holiday that is running right now, and one that already ended. The
-- running one ends tomorrow at 10:00 Cairo wall clock, built from the Cairo
-- date rather than from now() + 2 hours: that expression crosses midnight
-- whenever the suite runs after 22:00 Cairo, and the day-offset assertion
-- below then failed on a clean tree (the offset was 1, not 0).
insert into branch_closures (branch_id, starts_at, ends_at, reason) values
  ('f163b000-0000-4000-8000-000000000001', now() - interval '1 hour',
   (date_trunc('day', now() at time zone 'Africa/Cairo') + interval '1 day'
      + interval '10 hours') at time zone 'Africa/Cairo',
   '{"ar": "عيد", "en": "Holiday"}'),
  ('f163b000-0000-4000-8000-000000000001', now() - interval '3 days', now() - interval '2 days',
   '{"ar": "قديم", "en": "Past"}');

-- one row, for the active branch only
select t_assert(
  (select count(*) from vendor_page_hours('f1630000-0000-4000-8000-000000000001')) = 1,
  'only the active branch of the vendor is returned');

select t_assert(
  (select branch_id from vendor_page_hours('f1630000-0000-4000-8000-000000000001'))
    = 'f163b000-0000-4000-8000-000000000001',
  'the row is the branch customers can order from');

select t_assert(
  (select branch_name ->> 'ar' from vendor_page_hours('f1630000-0000-4000-8000-000000000001')) = 'الفرع',
  'the branch name comes back in both languages');

-- the week: three rows, in weekday then opening order
select t_assert(
  (select jsonb_array_length(hours) from vendor_page_hours('f1630000-0000-4000-8000-000000000001')) = 3,
  'a split shift keeps both of its rows');

select t_assert(
  (select hours -> 0 ->> 'opens' from vendor_page_hours('f1630000-0000-4000-8000-000000000001')) = '09:00'
  and (select hours -> 0 ->> 'closes' from vendor_page_hours('f1630000-0000-4000-8000-000000000001')) = '14:00',
  'the first window is the morning shift, as HH24:MI');

select t_assert(
  (select hours -> 2 ->> 'weekday' from vendor_page_hours('f1630000-0000-4000-8000-000000000001')) = '1'
  and (select hours -> 2 ->> 'closes' from vendor_page_hours('f1630000-0000-4000-8000-000000000001')) = '02:00',
  'a window that closes after midnight keeps its own times');

-- the closure: the running one, with the moment it ends, and not the past one
select t_assert(
  (select closure ->> 'reason' from vendor_page_hours('f1630000-0000-4000-8000-000000000001')) like '%Holiday%',
  'the closure covering now is the one returned');

select t_assert(
  (select (closure ->> 'ends_local')::timestamp from vendor_page_hours('f1630000-0000-4000-8000-000000000001'))
    = date_trunc('day', now() at time zone 'Africa/Cairo') + interval '1 day' + interval '10 hours',
  'the closure ends at Cairo wall-clock time, not UTC');

select t_assert(
  (select (closure ->> 'ends_day_offset')::int from vendor_page_hours('f1630000-0000-4000-8000-000000000001')) = 1,
  'a closure ending tomorrow carries day offset 1');

-- a closure that runs further out says so by offset, not by the phone's clock,
-- and the one that ends last is the one reported
insert into branch_closures (branch_id, starts_at, ends_at, reason) values
  ('f163b000-0000-4000-8000-000000000001', now() - interval '1 hour',
   (date_trunc('day', now() at time zone 'Africa/Cairo') + interval '2 days'
      + interval '10 hours') at time zone 'Africa/Cairo',
   '{"ar": "لاحقًا", "en": "Later"}');
select t_assert(
  (select (closure ->> 'ends_day_offset')::int from vendor_page_hours('f1630000-0000-4000-8000-000000000001')) = 2,
  'the closure that ends latest decides the day offset');
delete from branch_closures
 where branch_id = 'f163b000-0000-4000-8000-000000000001'
   and reason ->> 'en' = 'Later';

-- a branch that only ever had the plain text name: the read still has to hand
-- back a bilingual object, or the app shows an unnamed heading
insert into vendor_branches (id, vendor_id, name, name_i18n, is_active, created_at) values
  ('f163b000-0000-4000-8000-000000000021', 'f1630000-0000-4000-8000-000000000001',
   'Plain', null, true, now() - interval '20 days');
select t_assert(
  (select branch_name ->> 'en' from vendor_page_hours('f1630000-0000-4000-8000-000000000001')
    where branch_id = 'f163b000-0000-4000-8000-000000000021') = 'Plain',
  'a branch with only a plain name still reads in English');
select t_assert(
  (select branch_name ->> 'ar' from vendor_page_hours('f1630000-0000-4000-8000-000000000001')
    where branch_id = 'f163b000-0000-4000-8000-000000000021') = 'Plain',
  'a branch with only a plain name still reads in Arabic');

-- a vendor nobody published, and a vendor that does not exist
select t_assert(
  (select count(*) from vendor_page_hours('f1630000-0000-4000-8000-000000000002')) = 0,
  'a draft vendor has no hours to read');

select t_assert(
  (select count(*) from vendor_page_hours('f1630000-0000-4000-8000-0000000000ff')) = 0,
  'an unknown vendor answers with no rows rather than an error');

-- a branch with no hours still comes back, with an empty week
insert into vendor_branches (id, vendor_id, name, is_active, created_at) values
  ('f163b000-0000-4000-8000-000000000004', 'f1630000-0000-4000-8000-000000000001',
   'new', true, now());
select t_assert(
  (select hours from vendor_page_hours('f1630000-0000-4000-8000-000000000001')
    where branch_id = 'f163b000-0000-4000-8000-000000000004') = '[]'::jsonb,
  'a branch with no hours yet reads as an empty week, not a missing row');

-- the customer roles can call it, and the function is not open to everyone
select t_assert(
  to_regrole('anon') is null
  or has_function_privilege('anon', 'vendor_page_hours(uuid)', 'execute'),
  'a guest can read the hours');
select t_assert(
  to_regrole('authenticated') is null
  or has_function_privilege('authenticated', 'vendor_page_hours(uuid)', 'execute'),
  'a signed-in customer can read the hours');
-- PUBLIC is a pseudo-role, not a row in pg_roles, so the grant is read from the
-- function's own ACL rather than asked for by name
select t_assert(
  not exists (
    select 1
      from pg_proc p,
           aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
     where p.oid = 'vendor_page_hours(uuid)'::regprocedure
       and a.grantee = 0
       and a.privilege_type = 'EXECUTE'),
  'the function is not executable by everyone');

-- two branches created in the same transaction: the older-then-smaller rule
-- has to pick the same one place_order picks, or the page and the order name
-- different branches
insert into vendor_branches (id, vendor_id, name, is_active, created_at) values
  ('f163b000-0000-4000-8000-000000000011', 'f1630000-0000-4000-8000-000000000001',
   'tie-b', true, now() - interval '10 days'),
  ('f163b000-0000-4000-8000-000000000012', 'f1630000-0000-4000-8000-000000000001',
   'tie-a', true, now() - interval '10 days');
select t_assert(
  (select branch_id from vendor_page_hours('f1630000-0000-4000-8000-000000000001') limit 1)
    = (select id from vendor_branches
        where vendor_id = 'f1630000-0000-4000-8000-000000000001' and is_active
        order by created_at, id limit 1),
  'the first row is the branch place_order would pick, ties decided by id');

-- and it really answers as the customer role, not only on paper
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1630000-0000-4000-8000-0000000000aa"}', false);
select t_assert(
  (select count(*) from vendor_page_hours('f1630000-0000-4000-8000-000000000001')) = 5,
  'a signed-in caller reads every active branch');
reset role;

-- one visible line on success: t_assert raises on failure, so reaching this
-- means every assertion above held
select '116: all assertions passed' as result;

rollback;
