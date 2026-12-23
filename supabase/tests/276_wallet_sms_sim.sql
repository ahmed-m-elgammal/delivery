-- 0276: the queued confirmation carries the SIM that took the money. Rolls back.
--
-- The adopted app refuses a send with no simNumber, so a row with no slot is not
-- a small omission: the message never leaves the phone. The slot comes from the
-- inbound message that confirmed the payment, and a row with none is sent from
-- the main SIM by the function (supabase/functions/wallet-sms/gateway.ts).
reset role;
begin;
select set_config('request.jwt.claims', '', true);
-- the confirmation SMS is behind the customer flag (0247)
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values ('fc276000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc276000-0000-4000-8000-000000000001', 'google', true, 'T276 Customer', '01000027602');

insert into orders (id, customer_id, payment_method, total_payable, placed_at, address_phone) values
  ('fc276100-0000-4000-8000-000000000001', 'fc276000-0000-4000-8000-000000000001',
   'cash', 500, now(), '01000027601'),
  ('fc276100-0000-4000-8000-000000000002', 'fc276000-0000-4000-8000-000000000001',
   'cash', 500, now(), '01000027601'),
  ('fc276100-0000-4000-8000-000000000003', 'fc276000-0000-4000-8000-000000000001',
   'cash', 500, now(), '01000027601'),
  ('fc276100-0000-4000-8000-000000000004', 'fc276000-0000-4000-8000-000000000001',
   'cash', 500, now(), '01000027601');

insert into wallet_payment_claims
  (id, order_id, declared_reference, amount_piasters, status, expires_at)
values
  ('fc276200-0000-4000-8000-000000000001', 'fc276100-0000-4000-8000-000000000001',
   '027097076101', 500, 'declared', now() + interval '10 minutes'),
  ('fc276200-0000-4000-8000-000000000002', 'fc276100-0000-4000-8000-000000000002',
   '027097076102', 500, 'declared', now() + interval '10 minutes'),
  ('fc276200-0000-4000-8000-000000000003', 'fc276100-0000-4000-8000-000000000003',
   '027097076103', 500, 'declared', now() + interval '10 minutes'),
  ('fc276200-0000-4000-8000-000000000004', 'fc276100-0000-4000-8000-000000000004',
   '027097076104', 500, 'declared', now() + interval '10 minutes');

-- two messages: one that arrived on the second SIM, one the phone reported no
-- slot for at all
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   sim_number)
values
  ('fc276300-0000-4000-8000-000000000001', 't276', 'a1', 'incoming', '01025846123', 'one', now(), now(),
   500, '01010073990', '027097076101', 'parsed', 'arabic', 2),
  ('fc276300-0000-4000-8000-000000000002', 't276', 'a2', 'incoming', '01025846123', 'two', now(), now(),
   500, '01010073991', '027097076102', 'parsed', 'arabic', null),
  ('fc276300-0000-4000-8000-000000000003', 't276', 'a3', 'incoming', '01025846123', 'three', now(), now(),
   500, '01010073992', '027097076103', 'parsed', 'arabic', 1),
  -- a 0 is what the old e2e script posted. It means "the phone did not say", and
  -- it must not take the payment down with it when the row is queued
  ('fc276300-0000-4000-8000-000000000004', 't276', 'a4', 'incoming', '01025846123', 'four', now(), now(),
   500, '01010073993', '027097076104', 'parsed', 'arabic', 0);

update wallet_payment_claims
   set status = 'confirmed', confirmed_at = now(), match_kind = 'reference',
       inbound_message_id = 'fc276300-0000-4000-8000-000000000001'
 where id = 'fc276200-0000-4000-8000-000000000001';
update wallet_payment_claims
   set status = 'confirmed', confirmed_at = now(), match_kind = 'reference',
       inbound_message_id = 'fc276300-0000-4000-8000-000000000002'
 where id = 'fc276200-0000-4000-8000-000000000002';

select t_assert(
  (select sim_number from wallet_payment_sms
    where claim_id = 'fc276200-0000-4000-8000-000000000001') = 2,
  'the confirmation carries the SIM the money arrived on');
select t_assert(
  (select sim_number from wallet_payment_sms
    where claim_id = 'fc276200-0000-4000-8000-000000000002') is null,
  'a message with no slot leaves the row with none, and the function sends from SIM 1');
select t_assert(
  (select count(*) from wallet_payment_sms
    where order_id = 'fc276100-0000-4000-8000-000000000001') = 1,
  'one confirmation per paid order, still');
select t_assert(
  (select phone from wallet_payment_sms
    where claim_id = 'fc276200-0000-4000-8000-000000000001') = '01000027601',
  'and the number it goes to is the order''s own, not the SIM');

-- the immediate post is guarded: with no function URL set, the row is still
-- queued and pending, and the sweep is what sends it. A trigger that raised here
-- would have taken the payment with it.
select t_assert(
  (select state from wallet_payment_sms
    where claim_id = 'fc276200-0000-4000-8000-000000000001') = 'pending',
  'nothing is marked sent by the queue row itself');

-- and a URL that is set but unreachable must not raise either: the post is in a
-- block that catches everything, so the claim still commits
update settings set value = to_jsonb('http://127.0.0.1:9/wallet-sms'::text)
 where key = 'wallet_sms_function_url';
update wallet_payment_claims
   set status = 'confirmed', confirmed_at = now(), match_kind = 'reference',
       inbound_message_id = 'fc276300-0000-4000-8000-000000000003'
 where id = 'fc276200-0000-4000-8000-000000000003';
select t_assert(
  (select status from wallet_payment_claims
    where id = 'fc276200-0000-4000-8000-000000000003') = 'confirmed',
  'a confirmation commits even when the function cannot be reached');
select t_assert(
  (select sim_number from wallet_payment_sms
    where claim_id = 'fc276200-0000-4000-8000-000000000003') = 1,
  'and its row still carries the main SIM the message arrived on');

-- and the fourth claim, whose message carried a 0, is confirmed at the end so
-- the 0 is exercised with the URL set as well
update wallet_payment_claims
   set status = 'confirmed', confirmed_at = now(), match_kind = 'reference',
       inbound_message_id = 'fc276300-0000-4000-8000-000000000004'
 where id = 'fc276200-0000-4000-8000-000000000004';
select t_assert(
  (select count(*) from wallet_payment_sms
    where claim_id = 'fc276200-0000-4000-8000-000000000004') = 1,
  'a stored 0 still queues its confirmation instead of failing the payment');
select t_assert(
  (select sim_number from wallet_payment_sms
    where claim_id = 'fc276200-0000-4000-8000-000000000004') is null,
  'with no slot on the row, so the function sends from the main SIM');

-- the shipped values go back
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
update settings set value = 'null'::jsonb where key = 'wallet_sms_function_url';
rollback;
