-- 0277: the phone's delivery reports are stored, and they mark the send they
-- belong to. Rolls back.
--
-- Before this, "sent" in wallet_payment_sms meant the cloud accepted the job and
-- nothing more: a message the app refused to send looked identical to one the
-- customer received. The row that stayed silent here is the state those sat in.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values ('fc277000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc277000-0000-4000-8000-000000000001', 'google', true, 'T277 Customer', '01000027701');
insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc277100-0000-4000-8000-000000000001', 'fc277000-0000-4000-8000-000000000001',
   'cash', 500, now()),
  ('fc277100-0000-4000-8000-000000000002', 'fc277000-0000-4000-8000-000000000001',
   'cash', 500, now());
insert into wallet_payment_claims
  (id, order_id, declared_reference, amount_piasters, status, expires_at)
values
  ('fc277200-0000-4000-8000-000000000001', 'fc277100-0000-4000-8000-000000000001',
   '027097077101', 500, 'declared', now() + interval '10 minutes'),
  ('fc277200-0000-4000-8000-000000000002', 'fc277100-0000-4000-8000-000000000002',
   '027097077102', 500, 'declared', now() + interval '10 minutes');

-- two sends: one the phone will report on, one it never mentions. One row per
-- claim, which is the table's own rule (0244)
insert into wallet_payment_sms
  (id, claim_id, order_id, phone, order_code, amount_piasters, state, gateway_message_id)
values
  ('fc277300-0000-4000-8000-000000000001', 'fc277200-0000-4000-8000-000000000001',
   'fc277100-0000-4000-8000-000000000001', '01000027701', 'MK-277A', 500, 'sent', 'wallet-fc277300a'),
  ('fc277300-0000-4000-8000-000000000002', 'fc277200-0000-4000-8000-000000000002',
   'fc277100-0000-4000-8000-000000000002', '01000027701', 'MK-277B', 500, 'sent', 'wallet-fc277300b');

select t_assert(
  (select delivery_state from wallet_payment_sms where id = 'fc277300-0000-4000-8000-000000000001')
    is null,
  'a send the phone never reports on stays silent, which is what a send that never left looks like');

-- the three events the app fires, in the order it fires them
insert into wallet_payment_sms_events (device_id, message_id, event, sim_number, occurred_at) values
  ('t277', 'wallet-fc277300a', 'sms:sent', 1, now() - interval '2 minutes'),
  ('t277', 'wallet-fc277300a', 'sms:delivered', 1, now() - interval '1 minute');

select t_assert(
  (select delivery_state from wallet_payment_sms where id = 'fc277300-0000-4000-8000-000000000001')
    = 'delivered',
  'a delivered report marks the send it names');
select t_assert(
  (select delivered_at from wallet_payment_sms where id = 'fc277300-0000-4000-8000-000000000001')
    is not null,
  'and records when the carrier confirmed it');
select t_assert(
  (select delivery_state from wallet_payment_sms where id = 'fc277300-0000-4000-8000-000000000002')
    is null,
  'and a different send is not marked by it');

-- a failure carries the phone's own reason
insert into wallet_payment_sms_events (device_id, message_id, event, sim_number, reason, occurred_at)
values ('t277', 'wallet-fc277300b', 'sms:failed', 1, 'RESULT_ERROR_LIMIT_EXCEEDED', now());
select t_assert(
  (select delivery_state from wallet_payment_sms where id = 'fc277300-0000-4000-8000-000000000002')
    = 'failed',
  'a failed report marks the send as failed');
select t_assert(
  (select last_error from wallet_payment_sms where id = 'fc277300-0000-4000-8000-000000000002')
    = 'RESULT_ERROR_LIMIT_EXCEEDED',
  'and keeps the reason the phone gave, next to the send it belongs to');
select t_assert(
  (select state from wallet_payment_sms where id = 'fc277300-0000-4000-8000-000000000002')
    = 'sent',
  'while the send state still says what the cloud did, which was accept it');

-- the gateway retries an envelope, and a multipart message delivers once per
-- part: both are the same row, not a second one
insert into wallet_payment_sms_events (device_id, message_id, event, sim_number, occurred_at)
values ('t277', 'wallet-fc277300a', 'sms:delivered', 1, now())
on conflict (device_id, message_id, event) do nothing;
select t_assert(
  (select count(*) from wallet_payment_sms_events
    where device_id = 't277' and message_id = 'wallet-fc277300a' and event = 'sms:delivered') = 1,
  'a retried report is the same row');

-- an event for a message that is not ours is still stored: the phone's log is
-- the phone's log, and a send from the handset by hand is not an error
insert into wallet_payment_sms_events (device_id, message_id, event) values
  ('t277', 'someone-elses-message', 'sms:sent');
select t_assert(
  (select count(*) from wallet_payment_sms_events where message_id = 'someone-elses-message') = 1,
  'an event that names no send of ours is stored and marks nothing');

-- the shipped values go back
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
rollback;
