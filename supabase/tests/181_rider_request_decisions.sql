-- 0181 and 0182: the decision Ali takes, and the record it leaves.
--
--   1. every decision names the application it was taken on: an approve or a
--      reject with no token is refused, and so is one carrying a token that is
--      not the row's;
--   2. a decision the admin had on screen is refused once the applicant has
--      cancelled and asked again, and nothing is approved by it; a cancel from
--      that older screen cannot take the newer request back either;
--   3. restore is its own word: a versioned approve cannot bring a revoked
--      rider back, a restore cannot approve a pending request, and a revoke
--      needs an approved row;
--   4. approve and restore refuse an applicant whose account was deleted;
--   5. a stored value that is not a phone number is not one: letters and an
--      over-long string are refused, and the separators people type are not;
--   6. Add Rider by email leaves a record, and says when it overrode a decision;
--   7. the queue payload carries the token, and every request, cancel and
--      decision leaves its own audit_log row.
-- Self-contained: ids use the f181 prefix, and it rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 asks and cancels, 2 rides, 3 was refused, 4 was revoked, 5 is pending,
-- 6 has half a number, 7 is pending but deleted, 8 was revoked but deleted,
-- a is Ali
insert into auth.users (id) values
  ('f1810000-0000-4000-8000-000000000001'),
  ('f1810000-0000-4000-8000-000000000002'),
  ('f1810000-0000-4000-8000-000000000003'),
  ('f1810000-0000-4000-8000-000000000004'),
  ('f1810000-0000-4000-8000-000000000005'),
  ('f1810000-0000-4000-8000-000000000006'),
  ('f1810000-0000-4000-8000-000000000007'),
  ('f1810000-0000-4000-8000-000000000008'),
  ('f1810000-0000-4000-8000-00000000000a');
insert into users (id, auth_provider, display_name, email, phone, profile_complete, deleted_at) values
  ('f1810000-0000-4000-8000-000000000001', 'google', 'Asks Twice', 'asks@example.com', '01000001811', true, null),
  ('f1810000-0000-4000-8000-000000000002', 'google', 'Rider', 'rider2@example.com', '01000001812', true, null),
  ('f1810000-0000-4000-8000-000000000003', 'google', 'Was Refused', 'refused2@example.com', '01000001813', true, null),
  ('f1810000-0000-4000-8000-000000000004', 'google', 'Was Stopped', 'stopped2@example.com', '01000001814', true, null),
  ('f1810000-0000-4000-8000-000000000005', 'google', 'Waiting', 'waiting@example.com', '01000001815', true, null),
  ('f1810000-0000-4000-8000-000000000006', 'google', 'Half A Number', 'half2@example.com', '12345', false, null),
  ('f1810000-0000-4000-8000-000000000007', 'google', 'Gone', 'gone@example.com', '01000001817', true, now()),
  ('f1810000-0000-4000-8000-000000000008', 'google', 'Gone Too', 'gone2@example.com', '01000001818', true, now()),
  ('f1810000-0000-4000-8000-00000000000a', 'google', 'Ali', 'ali2@example.com', '01000001810', true, null);
-- requested_at is NOT NULL (0002:24), so the admin row takes the default
insert into user_roles (user_id, role, status, requested_at, decided_by, decided_at) values
  ('f1810000-0000-4000-8000-000000000002', 'rider', 'approved', now() - interval '10 days',
   'f1810000-0000-4000-8000-00000000000a', now() - interval '9 days'),
  ('f1810000-0000-4000-8000-000000000003', 'rider', 'rejected', now() - interval '5 days',
   'f1810000-0000-4000-8000-00000000000a', now() - interval '4 days'),
  ('f1810000-0000-4000-8000-000000000004', 'rider', 'revoked', now() - interval '6 days',
   'f1810000-0000-4000-8000-00000000000a', now() - interval '5 days'),
  ('f1810000-0000-4000-8000-000000000005', 'rider', 'requested', now() - interval '2 hours',
   null, null),
  ('f1810000-0000-4000-8000-000000000007', 'rider', 'requested', now() - interval '1 hour',
   null, null),
  ('f1810000-0000-4000-8000-000000000008', 'rider', 'revoked', now() - interval '7 days',
   'f1810000-0000-4000-8000-00000000000a', now() - interval '6 days');
insert into user_roles (user_id, role, status) values
  ('f1810000-0000-4000-8000-00000000000a', 'admin', 'approved');
insert into riders (user_id) values ('f1810000-0000-4000-8000-000000000002');

create temp table seen_181 (user_id uuid, generation uuid);
grant all on seen_181 to authenticated;

-- 1. a decision names the application it was taken on
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-00000000000a"}', false);
insert into seen_181
  select user_id, request_generation from user_roles
   where user_id = 'f1810000-0000-4000-8000-000000000005' and role = 'rider';
-- the old dashboard's two-argument call: the default is gone, so it does not
-- resolve at all rather than quietly becoming a restore
do $q$
begin
  begin
    perform admin_decide_rider('f1810000-0000-4000-8000-000000000005', 'approve');
    raise exception 'TEST FAILED: a two-argument approve resolved';
  exception when undefined_function then null;
  end;
  begin
    perform admin_decide_rider('f1810000-0000-4000-8000-000000000005', 'reject');
    raise exception 'TEST FAILED: a two-argument reject resolved';
  exception when undefined_function then null;
  end;
end $q$;
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000005', 'approve', gen_random_uuid())$q$)
  = 'admin_money:request_changed',
  'a token that is not this row is refused, not applied to whatever is pending');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000005', 'approve',
    (select generation from seen_181))$q$) = 'ok',
  'the queue decision carrying the token the admin saw is applied');
select t_assert(
  (select status from user_roles
    where user_id = 'f1810000-0000-4000-8000-000000000005' and role = 'rider')
  = 'approved',
  'the request it named is the one that became approved');
select t_assert(
  exists (select 1 from riders where user_id = 'f1810000-0000-4000-8000-000000000005'),
  'and the approval still creates the riders row');

-- 2. a stale decision, and a stale cancel, on a request that moved
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms('select request_rider_role()') = 'ok', 'the customer asks');
insert into seen_181
  select user_id, request_generation from user_roles
   where user_id = 'f1810000-0000-4000-8000-000000000001' and role = 'rider';
select t_assert(t_ms($q$select cancel_rider_request(
    (select generation from seen_181))$q$) = 'ok',
  'then takes the request back, naming it');
select t_assert(t_ms('select request_rider_role()') = 'ok',
  'and asks again, which is a new application with a new token');
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-00000000000a"}', false);
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000001', 'approve',
    (select generation from seen_181))$q$) = 'admin_money:request_changed',
  'the decision the admin had on screen no longer matches the request');
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms($q$select cancel_rider_request(
    (select generation from seen_181))$q$) = 'rider:request_changed',
  'and a screen left open cannot cancel the newer request either');
select t_assert(
  (select status from user_roles
    where user_id = 'f1810000-0000-4000-8000-000000000001' and role = 'rider')
  = 'requested',
  'nothing was approved and the newer request is still waiting');

-- 3. restore is its own word
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-00000000000a"}', false);
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000004', 'revoke',
    (select request_generation from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000004' and role = 'rider'))$q$)
  = 'admin_money:not_a_rider',
  'a revoked row cannot be revoked again');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000004', 'approve',
    (select request_generation from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000004' and role = 'rider'))$q$)
  = 'admin_money:request_changed',
  'a versioned approve cannot restore a revoked rider');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000004', 'restore',
    gen_random_uuid())$q$) = 'admin_money:request_changed',
  'a restore names the row it was taken on too');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000004', 'restore',
    (select request_generation from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000004' and role = 'rider'))$q$) = 'ok',
  'the explicit restore is what brings a revoked rider back');
select t_assert(
  (select status from user_roles
    where user_id = 'f1810000-0000-4000-8000-000000000004' and role = 'rider')
  = 'approved',
  'the restored rider is approved again');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000004', 'restore',
    (select request_generation from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000004' and role = 'rider'))$q$)
  = 'admin_money:request_changed',
  'and a restore on an approved row is refused: there is nothing to restore');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000001', 'restore',
    (select request_generation from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000001' and role = 'rider'))$q$)
  = 'admin_money:request_changed',
  'a pending request is approved or rejected, never restored');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000001', 'revoke',
    (select request_generation from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000001' and role = 'rider'))$q$)
  = 'admin_money:not_a_rider',
  'and a pending request is never revoked');

-- 4. a deleted applicant cannot be approved or restored onto the board
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000007', 'approve',
    (select request_generation from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000007' and role = 'rider'))$q$)
  = 'admin_money:no_account',
  'a request from a deleted account is not approved');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000008', 'restore',
    (select request_generation from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000008' and role = 'rider'))$q$)
  = 'admin_money:no_account',
  'and a deleted account is not restored');

-- 5. a stored value that is not a phone number is not one
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-000000000006"}', false);
select t_assert(t_ms('select request_rider_role()') = 'rider:no_phone',
  'a five-digit number is not a number to ring');
reset role;
update users set phone = 'call me maybe' where id = 'f1810000-0000-4000-8000-000000000006';
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-000000000006"}', false);
select t_assert(t_ms('select request_rider_role()') = 'rider:no_phone',
  'letters are refused rather than stripped');
reset role;
update users set phone = '+20 (100) 000-1816' where id = 'f1810000-0000-4000-8000-000000000006';
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-000000000006"}', false);
select t_assert(t_ms('select request_rider_role()') = 'ok',
  'the separators people type are accepted');
reset role;
update users set phone = '+20 (100) 000-1816 000 000 000 0'
 where id = 'f1810000-0000-4000-8000-000000000006';
delete from user_roles where user_id = 'f1810000-0000-4000-8000-000000000006';
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-000000000006"}', false);
select t_assert(t_ms('select request_rider_role()') = 'rider:no_phone',
  'a value longer than the server stores is refused');

-- 6. Add Rider by email leaves a record, and says what it overrode
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-00000000000a"}', false);
select admin_create_rider('refused2@example.com', null);
reset role;
select t_assert(
  (select status from user_roles
    where user_id = 'f1810000-0000-4000-8000-000000000003' and role = 'rider') = 'approved',
  'Add Rider still makes a rider, as 0059 did');
select t_assert(
  exists (select 1 from audit_log
           where row_id = 'f1810000-0000-4000-8000-000000000003'
             and action = 'rider_added_by_admin'
             and (diff ->> 'overrode_decision')::boolean),
  'and the override it performed is in the record');

-- 7. the queue carries the token, and every step leaves a row
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-00000000000a"}', false);
select t_assert(
  not exists (select 1 from jsonb_array_elements(admin_riders_list()) e
               where e ->> 'request_generation' is null),
  'every row in the queue payload carries the token a decision needs');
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
           where row_id = 'f1810000-0000-4000-8000-000000000005'
             and action = 'rider_approved'),
  'an approval leaves its row');
select t_assert(
  exists (select 1 from audit_log
           where row_id = 'f1810000-0000-4000-8000-000000000004'
             and action = 'rider_restored'),
  'and so does a restore');

select '181 (decisions): all assertions passed' as result;

rollback;
