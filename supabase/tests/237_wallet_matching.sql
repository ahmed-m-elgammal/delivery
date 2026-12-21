-- 0237: the three locks, in the order they are applied.
--
-- One message at a time, each with its own order and claim, so a failure names
-- the rule that broke rather than the fixture. Rolls back.
reset role;
begin;
-- the single-session runner can hand this file the claims the previous test
-- left set; nothing below is meant to run as a signed-in user yet
select set_config('request.jwt.claims', '', true);

insert into auth.users (id) values ('fc237000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc237000-0000-4000-8000-000000000001', 'google', true, 'T237 Customer', '01000023701');

-- everything is measured from the real sample's own operation time
create temporary table t237 (k text primary key, v timestamptz);
insert into t237 values ('at', '2026-12-21 13:34:00+02');

insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc237100-0000-4000-8000-000000000001', 'fc237000-0000-4000-8000-000000000001', 'cash', 500,
   (select v from t237 where k = 'at') - interval '10 minutes'),
  ('fc237100-0000-4000-8000-000000000002', 'fc237000-0000-4000-8000-000000000001', 'cash', 600,
   (select v from t237 where k = 'at') - interval '10 minutes'),
  ('fc237100-0000-4000-8000-000000000003', 'fc237000-0000-4000-8000-000000000001', 'cash', 500,
   (select v from t237 where k = 'at') - interval '10 minutes'),
  ('fc237100-0000-4000-8000-000000000004', 'fc237000-0000-4000-8000-000000000001', 'cash', 500,
   (select v from t237 where k = 'at') - interval '10 minutes'),
  ('fc237100-0000-4000-8000-000000000005', 'fc237000-0000-4000-8000-000000000001', 'cash', 500,
   (select v from t237 where k = 'at') - interval '5 minutes'),
  ('fc237100-0000-4000-8000-000000000006', 'fc237000-0000-4000-8000-000000000001', 'cash', 500,
   (select v from t237 where k = 'at') - interval '40 minutes'),
  ('fc237100-0000-4000-8000-000000000007', 'fc237000-0000-4000-8000-000000000001', 'cash', 500,
   (select v from t237 where k = 'at') - interval '5 minutes'),
  ('fc237100-0000-4000-8000-000000000008', 'fc237000-0000-4000-8000-000000000001', 'cash', 500,
   (select v from t237 where k = 'at') - interval '5 minutes'),
  ('fc237100-0000-4000-8000-000000000009', 'fc237000-0000-4000-8000-000000000001', 'cash', 500,
   (select v from t237 where k = 'at') - interval '10 minutes'),
  ('fc237100-0000-4000-8000-00000000000a', 'fc237000-0000-4000-8000-000000000001', 'cash', 500,
   (select v from t237 where k = 'at') - interval '10 minutes');

-- the primary path: a number read out of the customer's own SMS
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters) values
  ('fc237100-0000-4000-8000-000000000001', '027097061332', 500);
-- the same number, a different amount: not that transfer
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters) values
  ('fc237100-0000-4000-8000-000000000002', '027097061333', 600);
-- two orders claiming one number is not a match, it is a question
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters) values
  ('fc237100-0000-4000-8000-000000000003', '027097061334', 500),
  ('fc237100-0000-4000-8000-000000000004', '027097061334', 500);
-- the fallback: no number, the wallet and the amount and the window
insert into wallet_payment_claims (order_id, declared_payer_wallet, amount_piasters) values
  ('fc237100-0000-4000-8000-000000000005', '01010073991', 500);
insert into wallet_payment_claims (order_id, declared_payer_wallet, amount_piasters) values
  ('fc237100-0000-4000-8000-000000000006', '01010073992', 500);
insert into wallet_payment_claims (order_id, declared_payer_wallet, amount_piasters) values
  ('fc237100-0000-4000-8000-000000000007', '01010073993', 500),
  ('fc237100-0000-4000-8000-000000000008', '01010073993', 500);
-- two orders whose arithmetic has to be checked against the balance
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters) values
  ('fc237100-0000-4000-8000-000000000009', '027097061335', 500),
  ('fc237100-0000-4000-8000-00000000000a', '027097061336', 500);

-- one earlier message on our wallet, so the chain has something behind it
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_balance_piasters, parse_status)
values
  ('fc237200-0000-4000-8000-000000000000', 'dev', 'seed', 'incoming', '01025846123', 'seed',
   (select v from t237 where k = 'at') - interval '1 hour',
   (select v from t237 where k = 'at') - interval '1 hour', 100, 1000, 'parsed');

insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status)
values
  ('fc237200-0000-4000-8000-000000000001', 'dev', 'm1', 'incoming', '01025846123', 'm1',
   (select v from t237 where k = 'at'), (select v from t237 where k = 'at'), 500, '01010073990',
   '027097061332', 'parsed'),
  ('fc237200-0000-4000-8000-000000000002', 'dev', 'm2', 'incoming', '01025846123', 'm2',
   (select v from t237 where k = 'at'), (select v from t237 where k = 'at'), 500, '01010073990',
   '027097061333', 'parsed'),
  ('fc237200-0000-4000-8000-000000000003', 'dev', 'm3', 'incoming', '01025846123', 'm3',
   (select v from t237 where k = 'at'), (select v from t237 where k = 'at'), 500, '01010073990',
   '027097061334', 'parsed'),
  ('fc237200-0000-4000-8000-000000000004', 'dev', 'm4', 'incoming', '01025846123', 'm4',
   (select v from t237 where k = 'at'), (select v from t237 where k = 'at'), 500, '01010073991',
   null, 'parsed'),
  ('fc237200-0000-4000-8000-000000000005', 'dev', 'm5', 'incoming', '01025846123', 'm5',
   (select v from t237 where k = 'at'), (select v from t237 where k = 'at'), 500, '01010073992',
   null, 'parsed'),
  ('fc237200-0000-4000-8000-000000000006', 'dev', 'm6', 'incoming', '01025846123', 'm6',
   (select v from t237 where k = 'at'), (select v from t237 where k = 'at'), 500, '01010073993',
   null, 'parsed');

-- 1. exact reference and amount: matched, and the order is the one that claimed it
select t_assert(
  (match_wallet_message('fc237200-0000-4000-8000-000000000001') ->> 'result') = 'matched',
  'a typed transaction number that matches a claim is a match');
select t_assert(
  (match_wallet_message('fc237200-0000-4000-8000-000000000001') ->> 'result') = 'skipped',
  'a message already decided is never decided twice');
select t_assert(
  (select status from wallet_payment_claims where order_id = 'fc237100-0000-4000-8000-000000000001') = 'confirmed',
  'the claim behind the match is confirmed');
select t_assert(
  (select match_kind from inbound_wallet_messages where id = 'fc237200-0000-4000-8000-000000000001') = 'reference',
  'the row says the number decided it, not a window');

-- 2. the number is right and the amount is not
select t_assert(
  (match_wallet_message('fc237200-0000-4000-8000-000000000002') ->> 'why') = 'no_candidate',
  'the same number with a different amount is not the transfer');
select t_assert(
  (select status from wallet_payment_claims where order_id = 'fc237100-0000-4000-8000-000000000002') = 'declared',
  'and the order stays unpaid');

-- 3. two orders claiming one number
select t_assert(
  (match_wallet_message('fc237200-0000-4000-8000-000000000003') ->> 'why') = 'several_orders_claim_this_reference',
  'two orders claiming one number goes to the queue, never to a guess');

-- 4. the fallback: wallet, amount and a window that holds
select t_assert(
  (match_wallet_message('fc237200-0000-4000-8000-000000000004') ->> 'kind') = 'wallet_window',
  'a declared wallet and amount inside twenty minutes matches without a number');

-- 5. the fallback outside the window
select t_assert(
  (match_wallet_message('fc237200-0000-4000-8000-000000000005') ->> 'why') = 'no_candidate',
  'an order older than twenty minutes is not matched on wallet and amount');

-- 6. the fallback with two orders that look the same
select t_assert(
  (match_wallet_message('fc237200-0000-4000-8000-000000000006') ->> 'why') = 'several_orders_share_this_wallet_and_amount',
  'two orders of the same value from the same wallet goes to the queue');

-- 7. the balance did not move by the amount: even an exact number is not enough
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parsed_balance_piasters, parse_status)
values
  ('fc237200-0000-4000-8000-000000000007', 'dev', 'm7', 'incoming', '01025846123', 'm7',
   (select v from t237 where k = 'at'), (select v from t237 where k = 'at'), 500, '01010073994',
   '027097061335', 1400, 'parsed');
select t_assert(wallet_balance_chain('fc237200-0000-4000-8000-000000000007') = 'broken',
  'a balance that did not move by the amount does not chain');
select t_assert(
  (match_wallet_message('fc237200-0000-4000-8000-000000000007') ->> 'why') = 'balance_does_not_chain',
  'a message whose arithmetic does not chain stays in the queue even with a matching number');
select t_assert(
  (select status from wallet_payment_claims where order_id = 'fc237100-0000-4000-8000-000000000009') = 'declared',
  'and the order it would have paid stays unpaid');

-- 8. the next message chains off that one and matches
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parsed_balance_piasters, parse_status)
values
  ('fc237200-0000-4000-8000-000000000008', 'dev', 'm8', 'incoming', '01025846123', 'm8',
   (select v from t237 where k = 'at') + interval '1 minute',
   (select v from t237 where k = 'at') + interval '1 minute', 500, '01010073995',
   '027097061336', 1900, 'parsed');
select t_assert(wallet_balance_chain('fc237200-0000-4000-8000-000000000008') = 'ok',
  'the next message chains off the one before it');
select t_assert(
  (match_wallet_message('fc237200-0000-4000-8000-000000000008') ->> 'result') = 'matched',
  'and it matches on its own number');

-- 9. the sender's own copy of a transfer is never a payment for us
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_reference, parse_status)
values
  ('fc237200-0000-4000-8000-000000000009', 'dev', 'm9', 'outgoing', '01025846123', 'm9',
   (select v from t237 where k = 'at'), (select v from t237 where k = 'at'), 500,
   '027097061337', 'parsed');
select t_assert(
  (match_wallet_message('fc237200-0000-4000-8000-000000000009') ->> 'why') = 'not_an_incoming_transfer',
  'the sender-side copy carries the sender''s balance and never matches');

-- 10. a message with no amount cannot match anything, whatever it claims
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_reference, parse_status)
values
  ('fc237200-0000-4000-8000-00000000000a', 'dev', 'm10', 'incoming', '01025846123', 'm10',
   (select v from t237 where k = 'at'), (select v from t237 where k = 'at'), '027097061338', 'partial');
select t_assert(
  (match_wallet_message('fc237200-0000-4000-8000-00000000000a') ->> 'why') = 'no_amount',
  'a message with no parsed amount is queued, not matched');

rollback;
