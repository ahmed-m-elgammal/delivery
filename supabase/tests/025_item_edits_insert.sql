-- 0031: vendor members queue pending item_edits; nobody else can, and the
-- row cannot be forged as approved. Runs as the authenticated role. Rolls back.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
insert into auth.users (id) values
  ('f5111111-1111-4111-8111-111111111111'),
  ('f5222222-2222-4222-8222-222222222222'),
  ('f5333333-3333-4333-8333-333333333333');
insert into users (id, auth_provider) values
  ('f5111111-1111-4111-8111-111111111111', 'google'),
  ('f5222222-2222-4222-8222-222222222222', 'google'),
  ('f5333333-3333-4333-8333-333333333333', 'google');
insert into vendors (id, type_code, slug, name, status) values
  ('f5aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'restaurant', 'ie-a', '{"en": "A"}', 'active'),
  ('f5bbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'restaurant', 'ie-b', '{"en": "B"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('f5aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f5111111-1111-4111-8111-111111111111'),
  ('f5bbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'f5222222-2222-4222-8222-222222222222');
insert into items (id, vendor_id, name) values
  ('f5e00000-0000-4000-8000-000000000001', 'f5bbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', '{"en": "B item"}');

create or replace function t_try_insert(p_sql text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return true;
exception when insufficient_privilege or check_violation then
  return false;
end $f$;
grant execute on function t_try_insert(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f5111111-1111-4111-8111-111111111111"}', false);
select t_assert(t_try_insert($q$insert into item_edits (vendor_id, proposed, status, submitted_by)
  values ('f5aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"name": {"en": "X"}}', 'pending', 'f5111111-1111-4111-8111-111111111111')$q$),
  'vendor member queues a pending new item for their vendor');
select t_assert((select count(*) from item_edits) = 1, 'vendor reads back their own queued row');
select t_assert(not t_try_insert($q$insert into item_edits (vendor_id, proposed, status, submitted_by)
  values ('f5bbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', '{}', 'pending', 'f5111111-1111-4111-8111-111111111111')$q$),
  'vendor cannot queue for another vendor');
select t_assert(not t_try_insert($q$insert into item_edits (vendor_id, proposed, status, submitted_by)
  values ('f5aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{}', 'approved', 'f5111111-1111-4111-8111-111111111111')$q$),
  'vendor cannot insert an already approved row');
select t_assert(not t_try_insert($q$insert into item_edits (vendor_id, proposed, status, submitted_by)
  values ('f5aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{}', 'pending', 'f5222222-2222-4222-8222-222222222222')$q$),
  'vendor cannot queue as someone else');
select t_assert(not t_try_insert($q$insert into item_edits (vendor_id, proposed, status, submitted_by, reviewed_by)
  values ('f5aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{}', 'pending', 'f5111111-1111-4111-8111-111111111111', 'f5111111-1111-4111-8111-111111111111')$q$),
  'vendor cannot pre-fill a reviewer');
select t_assert(not t_try_insert($q$insert into item_edits (vendor_id, item_id, proposed, status, submitted_by)
  values ('f5aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f5e00000-0000-4000-8000-000000000001', '{}', 'pending', 'f5111111-1111-4111-8111-111111111111')$q$),
  'vendor cannot target another vendor''s live item');
select t_assert(not t_try_insert($q$insert into items (vendor_id, name)
  values ('f5aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"en": "direct"}')$q$),
  'vendor still cannot write a live item directly');
update item_edits set status = 'approved';
select t_assert((select count(*) from item_edits where status = 'approved') = 0,
  'vendor cannot approve their own row');
reset role;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f5333333-3333-4333-8333-333333333333"}', false);
select t_assert(not t_try_insert($q$insert into item_edits (vendor_id, proposed, status, submitted_by)
  values ('f5aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{}', 'pending', 'f5333333-3333-4333-8333-333333333333')$q$),
  'a user who is not staff cannot queue');
select t_assert((select count(*) from item_edits) = 0, 'a non-staff user reads no queue');
reset role;
rollback;
