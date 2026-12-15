-- 0186: presence cannot outlive the role.
--
--   1. an approved, live rider goes online and stays online;
--   2. a revoked role, or a deleted account, cannot be online: the write is
--      forced back, whatever path makes it (a shift start included);
--   3. the rows that predate the rule were cleared by the migration;
--   4. set_rider_online refuses a role that is not approved, and refuses a
--      deleted account even when the role still says approved.
-- Self-contained: ids use the f186 prefix, and it rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 rides, 2 rides and is deleted, 3 was stopped, a is Ali
insert into auth.users (id) values
  ('f1860000-0000-4000-8000-000000000001'),
  ('f1860000-0000-4000-8000-000000000002'),
  ('f1860000-0000-4000-8000-000000000003'),
  ('f1860000-0000-4000-8000-00000000000a');
insert into users (id, auth_provider, display_name, email, phone, profile_complete, deleted_at) values
  ('f1860000-0000-4000-8000-000000000001', 'google', 'Rides', 'rides186@example.com', '01000001861', true, null),
  ('f1860000-0000-4000-8000-000000000002', 'google', 'Gone', 'gone186@example.com', '01000001862', true, now()),
  ('f1860000-0000-4000-8000-000000000003', 'google', 'Stopped', 'stopped186@example.com', '01000001863', true, null),
  ('f1860000-0000-4000-8000-00000000000a', 'google', 'Ali', 'ali186@example.com', '01000001860', true, null);
insert into user_roles (user_id, role, status, decided_by, decided_at) values
  ('f1860000-0000-4000-8000-000000000001', 'rider', 'approved',
   'f1860000-0000-4000-8000-00000000000a', now() - interval '2 days'),
  ('f1860000-0000-4000-8000-000000000002', 'rider', 'approved',
   'f1860000-0000-4000-8000-00000000000a', now() - interval '2 days'),
  ('f1860000-0000-4000-8000-000000000003', 'rider', 'revoked',
   'f1860000-0000-4000-8000-00000000000a', now() - interval '2 days'),
  ('f1860000-0000-4000-8000-00000000000a', 'admin', 'approved', null, null);
insert into riders (user_id) values
  ('f1860000-0000-4000-8000-000000000001'),
  ('f1860000-0000-4000-8000-000000000002'),
  ('f1860000-0000-4000-8000-000000000003');

-- 1. an approved, live rider stays online
update riders set is_online = true where user_id = 'f1860000-0000-4000-8000-000000000001';
select t_assert(
  (select is_online from riders where user_id = 'f1860000-0000-4000-8000-000000000001'),
  'an approved, live rider can be online');

-- 2. presence is forced back for a role that is not approved, or a deleted
-- account, whatever path writes the flag
update riders set is_online = true where user_id = 'f1860000-0000-4000-8000-000000000003';
select t_assert(
  not (select is_online from riders where user_id = 'f1860000-0000-4000-8000-000000000003'),
  'a revoked rider cannot be online, even by a direct write');
update riders set is_online = true where user_id = 'f1860000-0000-4000-8000-000000000002';
select t_assert(
  not (select is_online from riders where user_id = 'f1860000-0000-4000-8000-000000000002'),
  'and neither can a deleted account whose role still says approved');

-- 3. set_rider_online refuses a role that is not approved
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"f1860000-0000-4000-8000-000000000003"}', false);
select t_assert(t_ms('select set_rider_online(true)') = 'rider:not_a_rider',
  'a stopped rider cannot turn driver mode on for themselves');
reset role;

-- 4. and it refuses an account that was deleted while the role says approved
select set_config('request.jwt.claims',
  '{"sub":"f1860000-0000-4000-8000-000000000002"}', false);
set role authenticated;
select t_assert(t_ms('select set_rider_online(true)') = 'rider:not_a_rider',
  'a deleted account cannot turn driver mode on either');
reset role;

select '186 (presence needs the role): all assertions passed' as result;

rollback;
