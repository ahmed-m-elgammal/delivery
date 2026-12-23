-- 0279: the sweep asks rather than takes, the attempt is counted when the row
-- leaves 'sending', and a delivery report never moves a row backwards. Rolls back.
--
-- Each assertion is one of the defects review found: a sweep that claimed the
-- row it posted (so the function's own claim could never win), an attempt spent
-- by a post nobody answered, a late sms:sent or sms:failed drawing over a
-- delivered message, and a retry taken on a send that is still in flight.
--
-- The fixtures are written as the owner, because wallet_payment_sms has a read
-- policy and no insert one; the calls under test are made as the admin the
-- screen uses.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values
  ('fc279000-0000-4000-8000-000000000001'),
  ('fc279000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc279000-0000-4000-8000-000000000001', 'google', true, 'T279 Admin', '01000027901'),
  ('fc279000-0000-4000-8000-000000000002', 'google', true, 'T279 Customer', '01000027902');
insert into user_roles (user_id, role, status) values
  ('fc279000-0000-4000-8000-000000000001', 'admin', 'approved');

insert into orders (id, customer_id, payment_method, total_payable, placed_at, address_phone)
select ('fc2791' || lpad(n::text, 2, '0') || '-0000-4000-8000-000000000001')::uuid,
       'fc279000-0000-4000-8000-000000000002', 'cash', 500, now(), '01000027902'
  from generate_series(1, 7) n;

insert into wallet_payment_claims (id, order_id, declared_reference, amount_piasters, status, expires_at)
select ('fc2792' || lpad(n::text, 2, '0') || '-0000-4000-8000-000000000001')::uuid,
       ('fc2791' || lpad(n::text, 2, '0') || '-0000-4000-8000-000000000001')::uuid,
       '0270970791' || lpad(n::text, 2, '0'), 500, 'declared', now() + interval '10 minutes'
  from generate_series(1, 7) n;

-- r1: posted, never answered, five minutes gone. r2: the same, on its last try.
-- r3: claimed by a call that never came back. r4: out right now. r5 and r6: sent,
-- with a report to come. r7: queued a moment ago, for the sweep to post.
insert into wallet_payment_sms
  (id, claim_id, order_id, phone, order_code, amount_piasters, state, attempts,
   gateway_message_id, delivery_state, updated_at)
values
  ('fc279300-0000-4000-8000-000000000001', 'fc279201-0000-4000-8000-000000000001',
   'fc279101-0000-4000-8000-000000000001', '01000027902', 'MK-279A', 500, 'pending', 0,
   null, null, now() - interval '6 minutes'),
  ('fc279300-0000-4000-8000-000000000002', 'fc279202-0000-4000-8000-000000000001',
   'fc279102-0000-4000-8000-000000000001', '01000027902', 'MK-279B', 500, 'pending', 2,
   null, null, now() - interval '6 minutes'),
  ('fc279300-0000-4000-8000-000000000003', 'fc279203-0000-4000-8000-000000000001',
   'fc279103-0000-4000-8000-000000000001', '01000027902', 'MK-279C', 500, 'sending', 0,
   null, null, now() - interval '6 minutes'),
  ('fc279300-0000-4000-8000-000000000004', 'fc279204-0000-4000-8000-000000000001',
   'fc279104-0000-4000-8000-000000000001', '01000027902', 'MK-279D', 500, 'sending', 1,
   'wallet-fc2793000000400080000003', null, now()),
  ('fc279300-0000-4000-8000-000000000005', 'fc279205-0000-4000-8000-000000000001',
   'fc279105-0000-4000-8000-000000000001', '01000027902', 'MK-279E', 500, 'sent', 1,
   'wallet-fc2793000000400080000004', null, now()),
  ('fc279300-0000-4000-8000-000000000006', 'fc279206-0000-4000-8000-000000000001',
   'fc279106-0000-4000-8000-000000000001', '01000027902', 'MK-279F', 500, 'sent', 1,
   'wallet-fc2793000000400080000005', null, now()),
  ('fc279300-0000-4000-8000-000000000007', 'fc279207-0000-4000-8000-000000000001',
   'fc279107-0000-4000-8000-000000000001', '01000027902', 'MK-279G', 500, 'pending', 0,
   null, null, now());

-- a function address and a post that answers, so the sweep's posting path runs
-- a temp table: the suite runs in one session and its api-role guard refuses a
-- public table without row level security, which a scratch log has no business
-- needing
create schema if not exists net;
create temp table t279_posts (body jsonb);
create or replace function net.http_post(
  url text,
  body jsonb default '{}'::jsonb,
  params jsonb default '{}'::jsonb,
  headers jsonb default '{}'::jsonb,
  timeout_milliseconds integer default 5000
) returns bigint language plpgsql as $f$
begin
  insert into t279_posts (body) values (body);
  return 1;
end $f$;
update settings set value = to_jsonb('https://example.test/functions/v1/wallet-sms'::text)
 where key = 'wallet_sms_function_url';

create or replace function t_fails_279(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_279(text, text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc279000-0000-4000-8000-000000000001"}', false);
select sweep_wallet_payment_sms();
reset role;

-- 1. a post nobody answered is one attempt, not three, and the row waits for
-- the function rather than being written off
select t_assert(
  (select attempts from wallet_payment_sms where id = 'fc279300-0000-4000-8000-000000000001') = 1,
  'an unanswered post counts as one attempt');
select t_assert(
  (select state from wallet_payment_sms where id = 'fc279300-0000-4000-8000-000000000001') = 'pending',
  'and the row is still waiting to be sent, not written off');
select t_assert(
  (select state from wallet_payment_sms where id = 'fc279300-0000-4000-8000-000000000002') = 'failed',
  'a row on its last attempt that nobody answered is failed, with its attempts spent');
select t_assert(
  (select attempts from wallet_payment_sms where id = 'fc279300-0000-4000-8000-000000000002') = 3,
  'three unanswered posts is three attempts');

-- 2. a claim nobody came back for is recovered, and the attempt is counted as
-- the row leaves 'sending' rather than when the post was made
select t_assert(
  (select state from wallet_payment_sms where id = 'fc279300-0000-4000-8000-000000000003') = 'pending',
  'a stale claim goes back in the queue');
select t_assert(
  (select attempts from wallet_payment_sms where id = 'fc279300-0000-4000-8000-000000000003') = 1,
  'and leaving sending is what counts the attempt');

-- 3. the sweep asks, it does not take: the row it posts is still pending and
-- still unclaimed, so the function's own conditional update is the only thing
-- that can authorise the send
select t_assert(
  (select count(*) from t279_posts
    where body ->> 'sms_id' = 'fc279300-0000-4000-8000-000000000007') >= 1,
  'the sweep posts the row it finds');
select t_assert(
  (select state from wallet_payment_sms where id = 'fc279300-0000-4000-8000-000000000007') = 'pending',
  'and leaves it pending: the function wins the claim itself, or nothing is sent');
select t_assert(
  (select attempts from wallet_payment_sms where id = 'fc279300-0000-4000-8000-000000000007') = 0,
  'a post costs no attempt until something answers');

-- 4. a report never moves a row backwards
insert into wallet_payment_sms_events (device_id, message_id, event, occurred_at) values
  ('t279', 'wallet-fc2793000000400080000004', 'sms:delivered', now() - interval '2 minutes'),
  ('t279', 'wallet-fc2793000000400080000004', 'sms:sent', now() - interval '1 minute');
select t_assert(
  (select delivery_state from wallet_payment_sms where id = 'fc279300-0000-4000-8000-000000000005')
    = 'delivered',
  'a sent report arriving after the delivery does not draw over it');

insert into wallet_payment_sms_events (device_id, message_id, event, reason, occurred_at)
values ('t279', 'wallet-fc2793000000400080000004', 'sms:failed', 'RESULT_ERROR_LIMIT_EXCEEDED', now());
select t_assert(
  (select delivery_state from wallet_payment_sms where id = 'fc279300-0000-4000-8000-000000000005')
    = 'delivered',
  'and neither does a failed one: the message arrived');
select t_assert(
  (select last_error from wallet_payment_sms where id = 'fc279300-0000-4000-8000-000000000005')
    = 'RESULT_ERROR_LIMIT_EXCEEDED',
  'while the reason the phone gave is still kept, because a part did fail');

-- an event older than the one that last moved the row is ignored
insert into wallet_payment_sms_events (device_id, message_id, event, occurred_at) values
  ('t279', 'wallet-fc2793000000400080000005', 'sms:sent', now() - interval '1 minute'),
  ('t279', 'wallet-fc2793000000400080000005', 'sms:failed', now() - interval '5 minutes');
select t_assert(
  (select delivery_state from wallet_payment_sms where id = 'fc279300-0000-4000-8000-000000000006')
    = 'sent',
  'a report older than the one already applied does not move the state');

-- 5. a send in flight is not retried: that is how the customer gets it twice
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc279000-0000-4000-8000-000000000001"}', false);
select t_assert(
  t_fails_279($q$select admin_retry_wallet_sms('fc279300-0000-4000-8000-000000000004')$q$, '22023'),
  'a send that is out right now cannot be retried');
reset role;

select t_assert(
  (select send_attempt from wallet_payment_sms where id = 'fc279300-0000-4000-8000-000000000004') = 1,
  'and its attempt did not move');

-- the shipped values go back
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
rollback;
