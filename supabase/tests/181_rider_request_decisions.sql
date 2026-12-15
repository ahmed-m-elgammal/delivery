-- 0181, 0182, 0183 and 0184: the decision Ali takes, and the record it leaves.
--
--   1. every decision names the revision of the state it was taken on: a
--      two-argument call does not resolve, a wrong revision is refused, and the
--      revision the admin saw is applied;
--   2. a decision the admin had on screen is refused once the applicant has
--      cancelled and asked again, and a cancel from that older screen cannot
--      take the newer request back either;
--   3. restore is its own word, and the revision moves on every transition: a
--      revoke captured before an approve-revoke-restore round trip stays stale;
--   4. approve and restore refuse an applicant whose account was deleted, and
--      deleting an account revokes its role access;
--   5. a stored value that is not a phone number is not one;
--   6. Add Rider by email leaves a record, and says when it overrode a decision;
--   7. the queue carries the revision, and the audit rows carry the application
--      they belong to.
-- Self-contained: ids use the f181 prefix, and it rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 asks and cancels, 2 rides, 3 was refused, 4 was revoked, 5 is pending,
-- 6 has half a number, 7 is pending but deleted, 8 was revoked but deleted,
-- 9 rides and is deleted here, a is Ali
insert into auth.users (id) values
  ('f1810000-0000-4000-8000-000000000001'),
  ('f1810000-0000-4000-8000-000000000002'),
  ('f1810000-0000-4000-8000-000000000003'),
  ('f1810000-0000-4000-8000-000000000004'),
  ('f1810000-0000-4000-8000-000000000005'),
  ('f1810000-0000-4000-8000-000000000006'),
  ('f1810000-0000-4000-8000-000000000007'),
  ('f1810000-0000-4000-8000-000000000008'),
  ('f1810000-0000-4000-8000-000000000009'),
  ('f1810000-0000-4000-8000-00000000000a'),
  ('f1810000-0000-4000-8000-00000000000b'),
  ('f1810000-0000-4000-8000-00000000000c');
insert into users (id, auth_provider, display_name, email, phone, profile_complete, deleted_at) values
  ('f1810000-0000-4000-8000-000000000001', 'google', 'Asks Twice', 'asks181@example.com', '01000001811', true, null),
  ('f1810000-0000-4000-8000-000000000002', 'google', 'Rider', 'rider181@example.com', '01000001812', true, null),
  ('f1810000-0000-4000-8000-000000000003', 'google', 'Was Refused', 'refused181@example.com', '01000001813', true, null),
  ('f1810000-0000-4000-8000-000000000004', 'google', 'Was Stopped', 'stopped181@example.com', '01000001814', true, null),
  ('f1810000-0000-4000-8000-000000000005', 'google', 'Waiting', 'waiting181@example.com', '01000001815', true, null),
  ('f1810000-0000-4000-8000-000000000006', 'google', 'Half A Number', 'half181@example.com', '12345', false, null),
  ('f1810000-0000-4000-8000-000000000007', 'google', 'Gone', 'gone181@example.com', '01000001817', true, now()),
  ('f1810000-0000-4000-8000-000000000008', 'google', 'Gone Too', 'gone2181@example.com', '01000001818', true, now()),
  ('f1810000-0000-4000-8000-000000000009', 'google', 'Leaves', 'leaves181@example.com', '01000001819', true, null),
  ('f1810000-0000-4000-8000-00000000000a', 'google', 'Ali', 'ali181@example.com', '01000001810', true, null),
  ('f1810000-0000-4000-8000-00000000000b', 'google', 'Fresh', 'fresh181@example.com', '01000001820', true, null),
  ('f1810000-0000-4000-8000-00000000000c', 'google', 'Still Stopped', 'stillstopped181@example.com', '01000001830', true, null);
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
   'f1810000-0000-4000-8000-00000000000a', now() - interval '6 days'),
  ('f1810000-0000-4000-8000-000000000009', 'rider', 'approved', now() - interval '8 days',
   'f1810000-0000-4000-8000-00000000000a', now() - interval '7 days'),
  ('f1810000-0000-4000-8000-00000000000c', 'rider', 'revoked', now() - interval '9 days',
   'f1810000-0000-4000-8000-00000000000a', now() - interval '8 days');
insert into user_roles (user_id, role, status) values
  ('f1810000-0000-4000-8000-00000000000a', 'admin', 'approved');
insert into riders (user_id) values
  ('f1810000-0000-4000-8000-000000000002'),
  ('f1810000-0000-4000-8000-000000000009');

create temp table seen_181 (user_id uuid, generation uuid, revision uuid);
grant all on seen_181 to authenticated;

-- 1. a decision names the revision of the state it was taken on
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-00000000000a"}', false);
insert into seen_181
  select user_id, request_generation, decision_revision from user_roles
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
end $q$;
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000005', 'approve', gen_random_uuid())$q$)
  = 'admin_money:request_changed',
  'a revision that is not this row is refused, not applied to whatever is pending');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000005', 'approve',
    (select revision from seen_181
      where user_id = 'f1810000-0000-4000-8000-000000000005'))$q$) = 'ok',
  'the decision carrying the revision the admin saw is applied');
select t_assert(
  (select status from user_roles
    where user_id = 'f1810000-0000-4000-8000-000000000005' and role = 'rider')
  = 'approved',
  'the request it named is the one that became approved');
select t_assert(
  exists (select 1 from riders where user_id = 'f1810000-0000-4000-8000-000000000005'),
  'and the approval still creates the riders row');
select t_assert(
  (select decision_revision from user_roles
    where user_id = 'f1810000-0000-4000-8000-000000000005' and role = 'rider')
  <> (select revision from seen_181
       where user_id = 'f1810000-0000-4000-8000-000000000005'),
  'the revision moved, so the click that approved it can never be replayed');

-- 2. a stale decision, and a stale cancel, on a request that moved
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms('select request_rider_role()') = 'ok', 'the customer asks');
insert into seen_181
  select user_id, request_generation, decision_revision from user_roles
   where user_id = 'f1810000-0000-4000-8000-000000000001' and role = 'rider';
select t_assert(t_ms($q$select cancel_rider_request(
    (select generation from seen_181
      where user_id = 'f1810000-0000-4000-8000-000000000001'))$q$) = 'ok',
  'then takes the request back, naming it');
select t_assert(t_ms('select request_rider_role()') = 'ok',
  'and asks again, which is a new application with a new token');
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-00000000000a"}', false);
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000001', 'approve',
    (select revision from seen_181
      where user_id = 'f1810000-0000-4000-8000-000000000001'))$q$)
  = 'admin_money:request_changed',
  'the decision the admin had on screen no longer matches the request');
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms($q$select cancel_rider_request(
    (select generation from seen_181
      where user_id = 'f1810000-0000-4000-8000-000000000001'))$q$)
  = 'rider:request_changed',
  'and a screen left open cannot cancel the newer request either');
select t_assert(
  (select status from user_roles
    where user_id = 'f1810000-0000-4000-8000-000000000001' and role = 'rider')
  = 'requested',
  'nothing was approved and the newer request is still waiting');

-- 3. restore is its own word, and the revision moves on every transition
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-00000000000a"}', false);
insert into seen_181
  select user_id, request_generation, decision_revision from user_roles
   where user_id = 'f1810000-0000-4000-8000-000000000002' and role = 'rider';
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000002', 'revoke',
    (select revision from seen_181
      where user_id = 'f1810000-0000-4000-8000-000000000002'))$q$) = 'ok',
  'Ali turns driver mode off for the rider who had it');
-- the revoke that just happened is stale the moment the row moves again
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000002', 'restore',
    (select decision_revision from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000002' and role = 'rider'))$q$) = 'ok',
  'and the explicit restore brings them back');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000002', 'revoke',
    (select revision from seen_181
      where user_id = 'f1810000-0000-4000-8000-000000000002'))$q$)
  = 'admin_money:request_changed',
  'the older revoke stays stale across the round trip: the row is approved again');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000002', 'restore',
    (select revision from seen_181
      where user_id = 'f1810000-0000-4000-8000-000000000002'))$q$)
  = 'admin_money:request_changed',
  'and so does the older restore');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000004', 'revoke',
    (select decision_revision from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000004' and role = 'rider'))$q$)
  = 'admin_money:not_a_rider',
  'a revoked row cannot be revoked again');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000004', 'approve',
    (select decision_revision from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000004' and role = 'rider'))$q$)
  = 'admin_money:request_changed',
  'a versioned approve cannot restore a revoked rider');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000004', 'restore',
    (select decision_revision from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000004' and role = 'rider'))$q$) = 'ok',
  'the explicit restore is what brings a revoked rider back');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000001', 'restore',
    (select decision_revision from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000001' and role = 'rider'))$q$)
  = 'admin_money:request_changed',
  'a pending request is approved or rejected, never restored');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000001', 'revoke',
    (select decision_revision from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000001' and role = 'rider'))$q$)
  = 'admin_money:not_a_rider',
  'and a pending request is never revoked');

-- 4. a deleted applicant cannot be approved or restored, and deleting an
-- account revokes the role access it had
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000007', 'approve',
    (select decision_revision from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000007' and role = 'rider'))$q$)
  = 'admin_money:no_account',
  'a request from a deleted account is not approved');
select t_assert(t_ms($q$select admin_decide_rider(
    'f1810000-0000-4000-8000-000000000008', 'restore',
    (select decision_revision from user_roles
      where user_id = 'f1810000-0000-4000-8000-000000000008' and role = 'rider'))$q$)
  = 'admin_money:no_account',
  'and a deleted account is not restored');
reset role;
update users set deleted_at = now() where id = 'f1810000-0000-4000-8000-000000000009';
select t_assert(
  (select status from user_roles
    where user_id = 'f1810000-0000-4000-8000-000000000009' and role = 'rider') = 'revoked',
  'deleting an account takes its driver mode with it');
select t_assert(
  exists (select 1 from audit_log
           where row_id = 'f1810000-0000-4000-8000-000000000009'
             and action = 'rider_account_deleted'),
  'and the deletion leaves a row behind');

-- 5. a stored value that is not a phone number is not one
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-000000000006"}', false);
set role authenticated;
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

-- 6. Add Rider by email makes a new rider and leaves a record, and it cannot
-- override a decision: Restore is the way back for a stopped account
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-00000000000a"}', false);
select t_assert(t_ms($q$select admin_create_rider('refused181@example.com', null)$q$)
  = 'admin_money:use_restore',
  'Add Rider refuses an account that was refused: Restore is the way back');
-- its own fixture, still revoked: stopped181 was restored in section 3 above
select t_assert(t_ms($q$select admin_create_rider('stillstopped181@example.com', null)$q$)
  = 'admin_money:use_restore',
  'and an account whose driver mode was taken away');
select admin_create_rider('fresh181@example.com', null);
reset role;
select t_assert(
  (select status from user_roles
    where user_id = 'f1810000-0000-4000-8000-00000000000b' and role = 'rider') = 'approved',
  'Add Rider still makes a rider for someone who never asked, as 0059 did');
select t_assert(
  exists (select 1 from audit_log
           where row_id = 'f1810000-0000-4000-8000-00000000000b'
             and action = 'rider_added_by_admin'
             and diff ->> 'status_from' = 'none'),
  'and the add is in the record');

-- 7. the queue carries the revision, and the audit rows carry the application
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"f1810000-0000-4000-8000-00000000000a"}', false);
select t_assert(
  not exists (select 1 from jsonb_array_elements(admin_riders_list()) e
               where e ->> 'decision_revision' is null),
  'every row in the queue payload carries the revision a decision names');
reset role;
select t_assert(
  exists (select 1 from audit_log
           where row_id = 'f1810000-0000-4000-8000-000000000001'
             and action = 'rider_requested'
             and diff ? 'request_generation'),
  'the request row names the application it wrote');
select t_assert(
  exists (select 1 from audit_log
           where row_id = 'f1810000-0000-4000-8000-000000000001'
             and action = 'rider_request_cancelled'
             and diff ? 'request_generation'),
  'and so does the cancel');
select t_assert(
  exists (select 1 from audit_log
           where row_id = 'f1810000-0000-4000-8000-000000000005'
             and action = 'rider_approved'
             and (diff ->> 'requested_at')::timestamptz < now() - interval '1 hour'),
  'an approval row carries the application''s own timestamp, not the decision time');
select t_assert(
  exists (select 1 from audit_log
           where row_id = 'f1810000-0000-4000-8000-000000000002'
             and action = 'rider_restored'
             and diff ? 'request_generation'),
  'and so does a restore');

select '181 (decisions): all assertions passed' as result;

rollback;
