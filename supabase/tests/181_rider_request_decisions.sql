-- 0181: the decision Ali takes, and the record it leaves.
--
--   1. a queue decision names the application it was taken on, and a reject
--      with no application named is refused;
--   2. a decision the admin had on screen is refused once the applicant has
--      cancelled and asked again, and nothing is approved by it;
--   3. a revoked rider cannot ask on their own, only the explicit restore
--      brings them back, and a versioned approve cannot restore;
--   4. revoke needs an approved row, so a pending request is never revoked;
--   5. a null decision is refused;
--   6. a number too short to ring is no number, and separators are dropped;
--   7. every request, cancel and decision leaves its own audit_log row, so
--      asking again does not erase who decided what.
-- Self-contained: ids use the f181 prefix, and it rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 asks and cancels, 2 rides, 3 was refused, 5 is pending, 6 has half a
-- number, a is Ali
insert into auth.users (id) values
  ('f1810000-0000-4000-8000-000000000001'),
  ('f1810000-0000-4000-8000-000000000002'),
  ('f1810000-0000-4000-8000-000000000003'),
  ('f1810000-0000-4000-8000-000000000005'),
  ('f1810000-0000-4000-8000-000000000006'),
  ('f1810000-0000-4000-8000-00000000000a');
insert into users (id, auth_provider, display_name, email, phone, profile_complete) values
  ('f1810000-0000-4000-8000-000000000001', 'google', 'Asks Twice', 'asks@example.com', '01000001781', true),
  ('f1810000-0000-4000-8000-000000000002', 'google', 'Rider', 'rider2@example.com', '01000001782', true),
  ('f1810000-0000-4000-8000-000000000003', 'google', 'Was Refused', 'refused2@example.com', '01000001783', true),
  ('f1810000-0000-4000-8000-000000000005', 'google', 'Waiting', 'waiting@example.com', '01000001785', true),
  ('f1810000-0000-4000-8000-000000000006', 'google', 'Half A Number', 'half2@example.com', '12345', false),
  ('f1810000-0000-4000-8000-00000000000a', 'google', 'Ali', 'ali2@example.com', '01000001780', true);
insert into user_roles (user_id, role, status, requested_at, decided_by, decided_at) values
  ('f1810000-0000-4000-8000-000000000002', 'rider', 'approved', now() - interval '10 days',
   'f1810000-0000-4000-8000-00000000000a', now() - interval '9 days'),
  ('f1810000-0000-4000-8000-000000000003', 'rider', 'rejected', now() - interval '5 days',
   'f1810000-0000-4000-8000-00000000000a', now() - interval '4 days'),
  ('f1810000-0000-4000-8000-000000000005', 'rider', 'requested', now() - interval '2 hours',
   null, null),
  ('f1810000-0000-4000-8000-00000000000a', 'admin', 'approved', null, null, null);
insert into riders (user_id) values ('f1810000-0000-4000-8000-000000000002');

create temp table seen_178 (user_id uuid, requested_at timestamptz);
grant all on seen_178 to authenticated;

-- 1. a queue decision names the application it was taken on
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-00000000000a"}', false);
insert into seen_178
  select user_id, requested_at from user_roles
   where user_id = 'f1810000-0000-4000-8000-000000000005' and role = 'rider';

select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000005', 'reject')$q$)
  = 'admin_money:invalid_decision',
  'a reject with no request named is refused, not applied to whatever is pending');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000005', 'approve',
    (select requested_at from seen_178))$q$) = 'ok',
  'the queue decision carrying the requested_at the admin saw is applied');
select t_assert(
  (select status from user_roles
    where user_id = 'f1810000-0000-4000-8000-000000000005' and role = 'rider')
  = 'approved',
  'the request it named is the one that became approved');
select t_assert(
  exists (select 1 from riders where user_id = 'f1810000-0000-4000-8000-000000000005'),
  'and the approval still creates the riders row');

-- 2. a stale decision cannot approve a request that was cancelled and asked
-- again in the meantime
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms('select request_rider_role()') = 'ok',
  'the customer asks');
insert into seen_178
  select user_id, requested_at from user_roles
   where user_id = 'f1810000-0000-4000-8000-000000000001' and role = 'rider';
select t_assert(t_ms('select cancel_rider_request()') = 'ok',
  'then takes the request back');
select t_assert(t_ms('select request_rider_role()') = 'ok',
  'and asks again, which is a new request');
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-00000000000a"}', false);
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000001', 'approve',
    (select requested_at from seen_178))$q$) = 'admin_money:request_changed',
  'the decision the admin had on screen no longer matches the request');
select t_assert(
  (select status from user_roles
    where user_id = 'f1810000-0000-4000-8000-000000000001' and role = 'rider')
  = 'requested',
  'and nothing was approved: the new request is still waiting');

-- 3. after a revoke, a versioned approve is stale and a restore is explicit
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000002', 'revoke')$q$) = 'ok',
  'Ali turns driver mode off for the rider who had it');
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-000000000002"}', false);
select t_assert(t_ms('select request_rider_role()') = 'rider:not_eligible',
  'a revoked rider cannot ask to come back on their own');
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-00000000000a"}', false);
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000002', 'approve',
    (select requested_at from seen_178))$q$) = 'admin_money:request_changed',
  'a versioned approve cannot restore a revoked rider');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000002', 'approve')$q$) = 'ok',
  'an approve with no version is the explicit restore');
select t_assert(
  (select status from user_roles
    where user_id = 'f1810000-0000-4000-8000-000000000002' and role = 'rider')
  = 'approved',
  'the restored rider is approved again');

-- 4. revoke needs an approved row, so a pending request is never revoked
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000001', 'revoke')$q$) = 'admin_money:not_a_rider',
  'a pending request is approved or rejected, never revoked');
select t_assert(
  (select status from user_roles
    where user_id = 'f1810000-0000-4000-8000-000000000001' and role = 'rider')
  = 'requested',
  'and the pending row is untouched');

-- 5. a null decision is refused, which `not in` alone does not catch
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000001', null)$q$) = 'admin_money:invalid_decision',
  'a null decision is refused');

-- 6. a number too short to ring is no number, and separators are dropped
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-000000000006"}', false);
select t_assert(t_ms('select request_rider_role()') = 'rider:no_phone',
  'a five-digit number is not a number to ring');
reset role;
update users set phone = '+20 100 000 1786'
 where id = 'f1810000-0000-4000-8000-000000000006';
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-000000000006"}', false);
select t_assert(t_ms('select request_rider_role()') = 'ok',
  'the same number written with spaces and a plus is accepted');
select t_assert(
  (select status from user_roles
    where user_id = 'f1810000-0000-4000-8000-000000000006' and role = 'rider')
  = 'requested',
  'and the request is written');

-- 7. the decisions are kept after the row has moved on
reset role;
select t_assert(
  exists (select 1 from audit_log
           where row_id = 'f1810000-0000-4000-8000-000000000001'
             and action = 'rider_requested'),
  'the request leaves its own row');
select t_assert(
  exists (select 1 from audit_log
           where row_id = 'f1810000-0000-4000-8000-000000000001'
             and action = 'rider_request_cancelled'),
  'a cancelled request stays in the record');
select t_assert(
  exists (select 1 from audit_log
           where row_id = 'f1810000-0000-4000-8000-000000000002'
             and action = 'rider_revoked')
  and exists (select 1 from audit_log
               where row_id = 'f1810000-0000-4000-8000-000000000002'
                 and action = 'rider_restored'),
  'a revoke and the restore that undid it are both in the record');

select '179 (decisions): all assertions passed' as result;

rollback;
