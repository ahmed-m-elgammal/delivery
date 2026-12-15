-- 0185: one lock order for the rider writers, Add Rider that cannot override a
-- decision, and a deletion that takes the rider off the board.
--
--   1. every writer takes the applicant's users row before it touches
--      user_roles, so a request and an Add Rider for the same person cannot
--      deadlock on opposite orders. The harness here runs one session, so the
--      rule is asserted where it lives: the function bodies;
--   2. Add Rider refuses a deleted account, and refuses a refused or a stopped
--      one with admin_money:use_restore;
--   3. deleting an account closes presence and any open shift in the same
--      transaction, as an admin revoke does.
-- Self-contained: ids use the f185 prefix, and it rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 is a pending applicant, 2 rides and is online, 3 was refused, 4 was
-- stopped, 5 is deleted with a pending request, a is Ali
insert into auth.users (id) values
  ('f1850000-0000-4000-8000-000000000001'),
  ('f1850000-0000-4000-8000-000000000002'),
  ('f1850000-0000-4000-8000-000000000003'),
  ('f1850000-0000-4000-8000-000000000004'),
  ('f1850000-0000-4000-8000-000000000005'),
  ('f1850000-0000-4000-8000-00000000000a');
insert into users (id, auth_provider, display_name, email, phone, profile_complete, deleted_at) values
  ('f1850000-0000-4000-8000-000000000001', 'google', 'Asks', 'asks185@example.com', '01000001851', true, null),
  ('f1850000-0000-4000-8000-000000000002', 'google', 'Rides', 'rides185@example.com', '01000001852', true, null),
  ('f1850000-0000-4000-8000-000000000003', 'google', 'Refused', 'refused185@example.com', '01000001853', true, null),
  ('f1850000-0000-4000-8000-000000000004', 'google', 'Stopped', 'stopped185@example.com', '01000001854', true, null),
  ('f1850000-0000-4000-8000-000000000005', 'google', 'Gone', 'gone185@example.com', '01000001855', true, now()),
  ('f1850000-0000-4000-8000-00000000000a', 'google', 'Ali', 'ali185@example.com', '01000001850', true, null);
insert into user_roles (user_id, role, status, decided_by, decided_at) values
  ('f1850000-0000-4000-8000-000000000001', 'rider', 'requested', null, null),
  ('f1850000-0000-4000-8000-000000000002', 'rider', 'approved',
   'f1850000-0000-4000-8000-00000000000a', now() - interval '2 days'),
  ('f1850000-0000-4000-8000-000000000003', 'rider', 'rejected',
   'f1850000-0000-4000-8000-00000000000a', now() - interval '2 days'),
  ('f1850000-0000-4000-8000-000000000004', 'rider', 'revoked',
   'f1850000-0000-4000-8000-00000000000a', now() - interval '2 days'),
  ('f1850000-0000-4000-8000-000000000005', 'rider', 'requested', null, null);
insert into user_roles (user_id, role, status) values
  ('f1850000-0000-4000-8000-00000000000a', 'admin', 'approved');
insert into riders (user_id) values ('f1850000-0000-4000-8000-000000000002');
insert into shifts (id, rider_id, started_at) values
  ('f1851000-0000-4000-8000-000000000001', 'f1850000-0000-4000-8000-000000000002',
   now() - interval '3 hours');
update riders
   set is_online = true,
       current_shift_id = 'f1851000-0000-4000-8000-000000000001'
 where user_id = 'f1850000-0000-4000-8000-000000000002';

-- 1. the lock order: users row first, then user_roles, in every writer
select t_assert(
  bool_and(
    position('from users u where u.id' in prosrc) > 0
    and position('from user_roles ur' in prosrc) > 0
    and position('from users u where u.id' in prosrc)
        < position('from user_roles ur' in prosrc)),
  'every rider writer locks the applicant before it touches user_roles')
  from pg_proc
 where proname in ('request_rider_role', 'admin_decide_rider', 'money_make_rider');
select t_assert(
  not exists (
    select 1 from pg_proc
     where proname in ('request_rider_role', 'admin_decide_rider', 'money_make_rider')
       and position('for no key update' in prosrc) = 0),
  'and each takes it with FOR NO KEY UPDATE, the mode the rest of the writers use');

-- 2. Add Rider refuses what it cannot legitimately do
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"f1850000-0000-4000-8000-00000000000a"}', false);
-- admin_create_rider looks the person up among live accounts, so a deleted one
-- is not found; money_make_rider checks deleted_at again as the backstop
select t_assert(t_ms($q$select admin_create_rider('gone185@example.com', null)$q$)
  = 'admin_money:user_not_found',
  'a deleted account cannot be made a rider');
select t_assert(t_ms($q$select admin_create_rider('refused185@example.com', null)$q$)
  = 'admin_money:use_restore',
  'a refused account is refused, and told to use Restore');
select t_assert(t_ms($q$select admin_create_rider('stopped185@example.com', null)$q$)
  = 'admin_money:use_restore',
  'and so is one whose driver mode was taken away');
reset role;
select t_assert(
  (select status from user_roles
    where user_id = 'f1850000-0000-4000-8000-000000000003' and role = 'rider') = 'rejected'
  and (select status from user_roles
        where user_id = 'f1850000-0000-4000-8000-000000000004' and role = 'rider') = 'revoked',
  'and neither row moved');
select t_assert(
  not exists (select 1 from audit_log
               where action = 'rider_added_by_admin'
                 and row_id in ('f1850000-0000-4000-8000-000000000003',
                                'f1850000-0000-4000-8000-000000000004')),
  'a refused add leaves no add row behind');

-- 3. deleting an account takes the rider off the board
select t_assert(
  (select is_online from riders where user_id = 'f1850000-0000-4000-8000-000000000002'),
  'the rider starts online, on a shift');
update users set deleted_at = now() where id = 'f1850000-0000-4000-8000-000000000002';
select t_assert(
  (select status from user_roles
    where user_id = 'f1850000-0000-4000-8000-000000000002' and role = 'rider') = 'revoked',
  'the deletion revokes the role');
select t_assert(
  not (select is_online from riders where user_id = 'f1850000-0000-4000-8000-000000000002'),
  'and takes the rider offline in the same transaction');
select t_assert(
  (select current_shift_id from riders
    where user_id = 'f1850000-0000-4000-8000-000000000002') is null,
  'with no shift left on the riders row');
select t_assert(
  (select ended_at from shifts
    where id = 'f1851000-0000-4000-8000-000000000001') is not null,
  'and the open shift closed');

select '185 (lock order and restore only): all assertions passed' as result;

rollback;
