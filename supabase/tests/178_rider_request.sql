-- 0178 and 0181: a signed-in customer asks to become a rider, Ali still
-- decides, and the person can take the request back. The request is 0178's; the
-- rules about asking again, the cooldown and the revoked row are 0181's, and
-- the decision the queue takes is checked in 181_rider_request_decisions.sql.
--
-- What is checked, as the RPC's permission shape:
--   1. an account with no phone cannot ask: Ali decides from name, email and
--      phone, so a request he cannot ring is not written;
--   2. once the phone is there the same account asks, and the row it writes is
--      'requested' with no decision on it and no riders row beside it;
--   3. asking again is the same request, not a second one, and it does not move
--      the requested_at the queue sorts on;
--   4. a guest can neither ask nor cancel;
--   5. an approved rider cannot ask, so a rider cannot take themselves off the
--      board by writing 'requested' over 'approved';
--   6. a refused applicant cannot ask again inside the cooldown and can once it
--      has passed, while a revoked rider cannot ask at all and keeps the row
--      the admin left;
--   7. the admin queue lists the request, requested rows first;
--   8. nothing about the request approves it: the account is still not a rider
--      until Ali decides, and the rider functions still refuse it;
--   9. the person can cancel a pending request, and cancelling cannot touch an
--      approved rider;
--  10. Ali's approve on that same row does make a rider, which is the whole
--      path: app request, admin queue, admin decision.
-- Self-contained: ids use the e176 prefix, and it rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 asks (no phone at first), 2 is an approved rider, 3 was rejected,
-- 4 was revoked, 5 has no phone, a is Ali
insert into auth.users (id) values
  ('e1760000-0000-4000-8000-000000000001'),
  ('e1760000-0000-4000-8000-000000000002'),
  ('e1760000-0000-4000-8000-000000000003'),
  ('e1760000-0000-4000-8000-000000000004'),
  ('e1760000-0000-4000-8000-000000000005'),
  ('e1760000-0000-4000-8000-000000000006'),
  ('e1760000-0000-4000-8000-00000000000a');
insert into users (id, auth_provider, display_name, email, phone, profile_complete) values
  ('e1760000-0000-4000-8000-000000000001', 'google', 'Wants Work', 'wants@example.com', '01000001761', true),
  ('e1760000-0000-4000-8000-000000000002', 'google', 'Rider Now', 'rider@example.com', '01000001762', true),
  ('e1760000-0000-4000-8000-000000000003', 'google', 'Was Refused', 'refused@example.com', '01000001763', true),
  ('e1760000-0000-4000-8000-000000000004', 'google', 'Was Stopped', 'stopped@example.com', '01000001764', true),
  ('e1760000-0000-4000-8000-000000000005', 'google', 'No Number', 'nonumber@example.com', null, false),
  ('e1760000-0000-4000-8000-000000000006', 'google', 'Half A Number', 'half@example.com', '12345', false),
  ('e1760000-0000-4000-8000-00000000000a', 'google', 'Ali', 'ali@example.com', '01000001760', true);
insert into user_roles (user_id, role, status, decided_by, decided_at) values
  ('e1760000-0000-4000-8000-000000000002', 'rider', 'approved', 'e1760000-0000-4000-8000-00000000000a', now()),
  ('e1760000-0000-4000-8000-000000000003', 'rider', 'rejected', 'e1760000-0000-4000-8000-00000000000a', now()),
  ('e1760000-0000-4000-8000-000000000004', 'rider', 'revoked', 'e1760000-0000-4000-8000-00000000000a', now()),
  ('e1760000-0000-4000-8000-00000000000a', 'admin', 'approved', null, null);
insert into riders (user_id) values ('e1760000-0000-4000-8000-000000000002');

create temp table asked_178 (user_id uuid, requested_at timestamptz);
grant all on asked_178 to authenticated;

-- 1. a request without a phone is refused, and writes nothing
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"e1760000-0000-4000-8000-000000000005"}', false);
select t_assert(t_ms('select request_rider_role()') = 'rider:no_phone',
  'an account with no phone number cannot ask');
select t_assert(
  not exists (select 1 from user_roles
               where user_id = 'e1760000-0000-4000-8000-000000000005'),
  'the refused request wrote no row');

-- 2. the same account asks once it has a number
reset role;
update users set phone = '01000001765' where id = 'e1760000-0000-4000-8000-000000000005';
set role authenticated;
select t_assert(t_ms('select request_rider_role()') = 'ok',
  'with a phone number the same account asks');
select t_assert(
  (select status = 'requested' and decided_by is null and decided_at is null
          and requested_at is not null
     from user_roles
    where user_id = 'e1760000-0000-4000-8000-000000000005' and role = 'rider'),
  'the request is a requested row with no decision on it');
select t_assert(
  not exists (select 1 from riders
               where user_id = 'e1760000-0000-4000-8000-000000000005'),
  'asking does not make a rider: riders stays empty until Ali approves');

-- 3. a second ask is the same request
select set_config('request.jwt.claims',
  '{"sub":"e1760000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms('select request_rider_role()') = 'ok',
  'a signed-in customer with a phone can ask for driver mode');
select t_assert(
  (select count(*) from user_roles
    where user_id = 'e1760000-0000-4000-8000-000000000001') = 1,
  'asking writes one row, not a second role');
insert into asked_178
  select user_id, requested_at from user_roles
   where user_id = 'e1760000-0000-4000-8000-000000000001' and role = 'rider';
select t_assert(t_ms('select request_rider_role()') = 'ok',
  'asking a second time is not an error');
select t_assert(
  (select requested_at from user_roles
    where user_id = 'e1760000-0000-4000-8000-000000000001' and role = 'rider')
  = (select requested_at from asked_178),
  'a second ask keeps its place in the queue instead of going to the back');

-- 4. a guest can neither ask nor cancel
reset role;
select set_config('request.jwt.claims', '{}', false);
set role authenticated;
select t_assert(t_ms('select request_rider_role()') = 'rider:not_signed_in',
  'a guest is refused with rider:not_signed_in');
select t_assert(t_ms('select cancel_rider_request(null)') = 'rider:not_signed_in',
  'a guest cannot cancel either');
reset role;
select t_assert(
  not exists (select 1 from user_roles where user_id is null),
  'the refused guest wrote no row');
select t_assert(
  has_function_privilege('authenticated', 'request_rider_role()', 'execute')
  and has_function_privilege('authenticated', 'cancel_rider_request(uuid)', 'execute'),
  'a signed-in account can call both');
select t_assert(
  not has_function_privilege('authenticated', 'rider_request_phone(uuid)', 'execute'),
  'the phone helper stays internal');
do $anon$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    perform t_assert(
      not has_function_privilege('anon', 'request_rider_role()', 'execute'),
      'a guest cannot call the request at all');
    perform t_assert(
      not has_function_privilege('anon', 'cancel_rider_request(uuid)', 'execute'),
      'a guest cannot call the cancel at all');
  end if;
end $anon$;

-- 5. an approved rider cannot ask, so cannot drop their own role
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"e1760000-0000-4000-8000-000000000002"}', false);
select t_assert(t_ms('select request_rider_role()') = 'rider:already_a_rider',
  'an approved rider is refused, so driver mode is only ever switched off by Ali');
select t_assert(
  (select status from user_roles
    where user_id = 'e1760000-0000-4000-8000-000000000002' and role = 'rider')
  = 'approved',
  'the refused rider is still approved');
select t_assert(
  exists (select 1 from riders
           where user_id = 'e1760000-0000-4000-8000-000000000002'),
  'the refused rider keeps their riders row');

-- 6. a refusal stands for the cooldown; a revoked rider cannot ask at all
select set_config('request.jwt.claims',
  '{"sub":"e1760000-0000-4000-8000-000000000003"}', false);
select t_assert(t_ms('select request_rider_role()') = 'rider:request_cooldown',
  'a refused applicant cannot ask again inside the cooldown');
select t_assert(
  (select status = 'rejected' from user_roles
    where user_id = 'e1760000-0000-4000-8000-000000000003' and role = 'rider'),
  'and the refusal is untouched by the refused request');
reset role;
update user_roles set decided_at = now() - interval '25 hours'
 where user_id = 'e1760000-0000-4000-8000-000000000003' and role = 'rider';
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"e1760000-0000-4000-8000-000000000003"}', false);
select t_assert(t_ms('select request_rider_role()') = 'ok',
  'past the cooldown the same account may ask again');
select t_assert(
  (select status = 'requested' and decided_by is null and decided_at is null
     from user_roles
    where user_id = 'e1760000-0000-4000-8000-000000000003' and role = 'rider'),
  'and the new request clears the old rejection');

select set_config('request.jwt.claims',
  '{"sub":"e1760000-0000-4000-8000-000000000004"}', false);
select t_assert(t_ms('select request_rider_role()') = 'rider:not_eligible',
  'a revoked rider cannot ask on their own: only the admin restore brings them back');
select t_assert(
  (select status = 'revoked' from user_roles
    where user_id = 'e1760000-0000-4000-8000-000000000004' and role = 'rider'),
  'and the revoked row is left exactly as it was');

-- 7. the admin queue reads it
select set_config('request.jwt.claims',
  '{"sub":"e1760000-0000-4000-8000-00000000000a"}', false);
select t_assert(
  exists (select 1 from jsonb_array_elements(admin_riders_list()) e
           where e ->> 'user_id' = 'e1760000-0000-4000-8000-000000000001'
             and e ->> 'status' = 'requested'),
  'the admin riders list carries the request Ali has to decide');
select t_assert(
  (admin_riders_list() -> 0 ->> 'status') = 'requested',
  'requests come first in the queue, ahead of the riders already approved');
select t_assert(
  exists (select 1 from jsonb_array_elements(admin_riders_list()) e
           where e ->> 'user_id' = 'e1760000-0000-4000-8000-000000000003'
             and e ->> 'status' = 'requested'),
  'the account that asked again is back in the queue');

-- 8. nothing about the request approves it
select set_config('request.jwt.claims',
  '{"sub":"e1760000-0000-4000-8000-000000000001"}', false);
select t_assert(not has_role('rider'),
  'a request is not a rider role: the app still opens the customer home');
select t_assert(t_ms('select set_rider_online(true)') = 'rider:not_a_rider',
  'and the rider functions still refuse the account that asked');

-- 9. the person can take the request back, and only a pending one
select t_assert(t_ms($q$select cancel_rider_request(
    (select request_generation from user_roles
      where user_id = 'e1760000-0000-4000-8000-000000000001' and role = 'rider'))$q$) = 'ok',
  'a pending request can be cancelled, naming the application it cancels');
select t_assert(
  not exists (select 1 from user_roles
               where user_id = 'e1760000-0000-4000-8000-000000000001'),
  'cancelling removes the row, so the queue no longer holds it');
select t_assert(t_ms('select cancel_rider_request(null)') = 'rider:no_request',
  'cancelling twice says there is nothing to cancel');
select t_assert(t_ms('select request_rider_role()') = 'ok',
  'after cancelling, the person can ask again');

select set_config('request.jwt.claims',
  '{"sub":"e1760000-0000-4000-8000-000000000002"}', false);
select t_assert(t_ms('select cancel_rider_request(null)') = 'rider:no_request',
  'an approved rider cannot cancel driver mode away');
select t_assert(
  (select status from user_roles
    where user_id = 'e1760000-0000-4000-8000-000000000002' and role = 'rider')
  = 'approved',
  'the approved row is untouched by a cancel');

-- 10. Ali's decision on that same row is what makes a rider
select set_config('request.jwt.claims',
  '{"sub":"e1760000-0000-4000-8000-00000000000a"}', false);
select t_assert(t_ms($q$select admin_decide_rider(
    'e1760000-0000-4000-8000-000000000001', 'approve',
    (select request_generation from user_roles
      where user_id = 'e1760000-0000-4000-8000-000000000001' and role = 'rider'))$q$) = 'ok',
  'Ali approves the request from the queue, naming the application he saw');
select set_config('request.jwt.claims',
  '{"sub":"e1760000-0000-4000-8000-000000000001"}', false);
select t_assert(has_role('rider'),
  'the approved account is a rider, and driver mode is on for it');
select t_assert(
  exists (select 1 from riders
           where user_id = 'e1760000-0000-4000-8000-000000000001'),
  'approval creates the riders row the rider home needs');
select t_assert(t_ms('select request_rider_role()') = 'rider:already_a_rider',
  'a rider approved this way cannot ask again either');

select '178: all assertions passed' as result;

rollback;
