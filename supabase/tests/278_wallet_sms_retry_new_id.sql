-- 0278: trying a text again is a new send, and the row says so. Rolls back.
--
-- The bug this holds shut: the id the function hands the gateway came from the
-- row alone, so "send again" posted the same id, the gateway answered 409, the
-- function counted it as sent, and the customer got nothing while the screen
-- kept saying Not delivered. The assertions here are about the row's own record:
-- a retry moves the attempt, the id the report will name is the new one, the
-- first attempt's reports can no longer move it, and a retry with no report
-- reads unconfirmed rather than delivered.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values
  ('fc278000-0000-4000-8000-000000000001'),
  ('fc278000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc278000-0000-4000-8000-000000000001', 'google', true, 'T278 Admin', '01000027801'),
  ('fc278000-0000-4000-8000-000000000002', 'google', true, 'T278 Customer', '01000027802');
insert into user_roles (user_id, role, status) values
  ('fc278000-0000-4000-8000-000000000001', 'admin', 'approved');

insert into orders (id, customer_id, payment_method, total_payable, placed_at, address_phone) values
  ('fc278100-0000-4000-8000-000000000001', 'fc278000-0000-4000-8000-000000000002',
   'cash', 500, now(), '01000027802'),
  ('fc278100-0000-4000-8000-000000000002', 'fc278000-0000-4000-8000-000000000002',
   'cash', 500, now(), '01000027802'),
  ('fc278100-0000-4000-8000-000000000003', 'fc278000-0000-4000-8000-000000000002',
   'cash', 500, now(), '01000027802');
insert into wallet_payment_claims
  (id, order_id, declared_reference, amount_piasters, status, expires_at)
values
  ('fc278200-0000-4000-8000-000000000001', 'fc278100-0000-4000-8000-000000000001',
   '027097078101', 500, 'declared', now() + interval '10 minutes'),
  ('fc278200-0000-4000-8000-000000000002', 'fc278100-0000-4000-8000-000000000002',
   '027097078102', 500, 'declared', now() + interval '10 minutes'),
  ('fc278200-0000-4000-8000-000000000003', 'fc278100-0000-4000-8000-000000000003',
   '027097078103', 500, 'declared', now() + interval '10 minutes');

-- s1 is the row an admin is looking at: the cloud accepted it, the phone then
-- said it failed. s2 went out and nobody has reported on it. s3 arrived.
-- The first attempt's id is the shape gateway.ts mints: wallet- and the first
-- 24 hex characters of the row id.
insert into wallet_payment_sms
  (id, claim_id, order_id, phone, order_code, amount_piasters, state, gateway_message_id, delivery_state)
values
  ('fc278300-0000-4000-8000-000000000001', 'fc278200-0000-4000-8000-000000000001',
   'fc278100-0000-4000-8000-000000000001', '01000027802', 'MK-278A', 500, 'sent',
   'wallet-fc2783000000400080000000', 'failed'),
  ('fc278300-0000-4000-8000-000000000002', 'fc278200-0000-4000-8000-000000000002',
   'fc278100-0000-4000-8000-000000000002', '01000027802', 'MK-278B', 500, 'sent',
   'wallet-fc2783000000400080000001', null),
  ('fc278300-0000-4000-8000-000000000003', 'fc278200-0000-4000-8000-000000000003',
   'fc278100-0000-4000-8000-000000000003', '01000027802', 'MK-278C', 500, 'sent',
   'wallet-fc2783000000400080000002', 'delivered');

create or replace function t_fails_278(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_278(text, text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc278000-0000-4000-8000-000000000001"}', false);

-- a row the phone reported failed can be tried again, even though the cloud
-- called it sent: that is the row the admin most needs, and 0252 refused it
select t_assert(
  (admin_retry_wallet_sms('fc278300-0000-4000-8000-000000000001') ->> 'sendAttempt')::int = 2,
  'a retry moves the row onto its second send');

select t_assert(
  (select send_attempt from wallet_payment_sms where id = 'fc278300-0000-4000-8000-000000000001') = 2,
  'and the row says which send it is on');
select t_assert(
  (select state from wallet_payment_sms where id = 'fc278300-0000-4000-8000-000000000001') = 'pending',
  'the retry puts it back in the outbox');
select t_assert(
  (select gateway_message_id from wallet_payment_sms where id = 'fc278300-0000-4000-8000-000000000001')
    is null,
  'the id of the send it replaces is gone, so that send''s late report cannot move this row');
select t_assert(
  (select delivery_state from wallet_payment_sms where id = 'fc278300-0000-4000-8000-000000000001')
    is null,
  'and the failure it carried is cleared: the new send has not been reported on yet');
select t_assert(
  (select delivered_at from wallet_payment_sms where id = 'fc278300-0000-4000-8000-000000000001')
    is null,
  'a retry never carries a delivery time from the attempt before it');

-- the function sends the new attempt under its own id (gateway.ts: wallet-<row>
-- for the first send, -r2 for the second). A report naming that id moves the row.
-- The write and the events are done as the owner: both tables are read-only for
-- the app's roles, and the function writes them with the service role.
reset role;
update wallet_payment_sms
   set state = 'sent', gateway_message_id = 'wallet-fc2783000000400080000000-r2'
 where id = 'fc278300-0000-4000-8000-000000000001';

insert into wallet_payment_sms_events (device_id, message_id, event, sim_number, occurred_at)
values ('t278', 'wallet-fc2783000000400080000000-r2', 'sms:delivered', 1, now());

select t_assert(
  (select delivery_state from wallet_payment_sms where id = 'fc278300-0000-4000-8000-000000000001')
    = 'delivered',
  'the report for the retried send moves the row');
select t_assert(
  (select delivered_at from wallet_payment_sms where id = 'fc278300-0000-4000-8000-000000000001')
    is not null,
  'and records when the carrier confirmed it');

-- a late report from the attempt before it is stored, and marks nothing: it
-- names a message this row no longer claims
insert into wallet_payment_sms_events (device_id, message_id, event, sim_number, occurred_at)
values ('t278', 'wallet-fc2783000000400080000000', 'sms:failed', 1, now());
select t_assert(
  (select count(*) from wallet_payment_sms_events
    where message_id = 'wallet-fc2783000000400080000000') = 1,
  'the late report is kept: the phone''s log is the phone''s log');
select t_assert(
  (select delivery_state from wallet_payment_sms where id = 'fc278300-0000-4000-8000-000000000001')
    = 'delivered',
  'and it does not overrule the report of the send that actually went');

-- the refusals are the screen's own calls, so they are made as the admin it uses
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc278000-0000-4000-8000-000000000001"}', false);

-- a row the phone delivered is not offered again
select t_assert(
  t_fails_278($q$select admin_retry_wallet_sms('fc278300-0000-4000-8000-000000000003')$q$, '22023'),
  'a message the phone delivered cannot be sent again');

-- and one that went out with no report is not "failed": it is unconfirmed, and
-- retrying it is still refused, because nothing says it did not arrive
select t_assert(
  t_fails_278($q$select admin_retry_wallet_sms('fc278300-0000-4000-8000-000000000002')$q$, '22023'),
  'a send with no report is not a failed one');

-- a customer cannot retry a send at all
select set_config('request.jwt.claims', '{"sub":"fc278000-0000-4000-8000-000000000002"}', false);
select t_assert(
  t_fails_278($q$select admin_retry_wallet_sms('fc278300-0000-4000-8000-000000000001')$q$, '42501'),
  'a customer cannot retry a send');

-- the shipped values go back
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
rollback;
