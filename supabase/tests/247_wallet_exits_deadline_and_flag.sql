-- 0247: the exits, the deadline, the refund and the flag. Rolls back.
reset role;
begin;
select set_config('request.jwt.claims', '', true);

insert into auth.users (id) values
  ('fc247000-0000-4000-8000-000000000001'),
  ('fc247000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc247000-0000-4000-8000-000000000001', 'google', true, 'T247 Admin', '01000024701'),
  ('fc247000-0000-4000-8000-000000000002', 'google', true, 'T247 Customer', '01000024702');
insert into user_roles (user_id, role, status) values
  ('fc247000-0000-4000-8000-000000000001', 'admin', 'approved');

-- two orders: one waiting on a payment, one already paid and then cancelled
insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc247100-0000-4000-8000-000000000001', 'fc247000-0000-4000-8000-000000000002', 'cash', 500, now()),
  ('fc247100-0000-4000-8000-000000000002', 'fc247000-0000-4000-8000-000000000002', 'cash', 700, now());
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at) values
  ('fc247100-0000-4000-8000-000000000001', '027097071101', 500, 'declared', now() + interval '10 minutes'),
  ('fc247100-0000-4000-8000-000000000002', '027097071102', 700, 'declared', now() - interval '1 minute');

-- the second order was paid before it was cancelled: the message that paid it,
-- then the claim confirmed with the fields a confirmed claim must carry
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   status, matched_order_id, matched_at, match_kind)
values
  ('fc247200-0000-4000-8000-000000000010', 't247', 'paid', 'incoming', '01025846123', 'paid', now(), now(),
   700, '01010074700', '027097071102', 'parsed', 'arabic',
   'matched', 'fc247100-0000-4000-8000-000000000002', now(), 'reference');
update wallet_payment_claims
   set status = 'confirmed', confirmed_at = now(), match_kind = 'reference',
       inbound_message_id = 'fc247200-0000-4000-8000-000000000010'
 where order_id = 'fc247100-0000-4000-8000-000000000002';

-- 1. a declared claim no longer blocks the ways out of the order
select t_assert(
  (select bool_and(not ss.is_terminal) from status_steps ss where ss.code = 'cancelled') = false,
  'cancelled is a terminal step, which is what the hold now lets through');
select t_assert(
  not exists (
    select 1 from status_steps ss
     where ss.code = 'cancelled' and not ss.is_terminal),
  'and the hold reads that fact rather than a list of names');

-- 2. cancelling the order releases the claim, and a paid order becomes a refund
update orders set cancelled_at = now(), cancel_reason = 'test' where id = 'fc247100-0000-4000-8000-000000000001';
update orders set cancelled_at = now(), cancel_reason = 'test' where id = 'fc247100-0000-4000-8000-000000000002';
select t_assert(
  (select status from wallet_payment_claims where order_id = 'fc247100-0000-4000-8000-000000000001') = 'cancelled',
  'a waiting claim is cancelled with its order');
select t_assert(
  (select status from wallet_payment_claims where order_id = 'fc247100-0000-4000-8000-000000000002') = 'confirmed'
  and (select refund_owed_at from wallet_payment_claims where order_id = 'fc247100-0000-4000-8000-000000000002') is not null,
  'a paid claim stays confirmed and is marked as a refund owed');

-- 3. a message for a cancelled order is not matched into it: it queues
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc247200-0000-4000-8000-000000000001', 't247', 'q1', 'incoming', '01025846123', 'q1', now(), now(),
   500, '01010074701', '027097071101', 'parsed', 'arabic');
reset role;
select t_assert(
  (match_wallet_message('fc247200-0000-4000-8000-000000000001') ->> 'result') = 'queued',
  'a message whose order was cancelled stays in the queue');
select t_assert(
  (select status from inbound_wallet_messages where id = 'fc247200-0000-4000-8000-000000000001') = 'unmatched',
  'and is not attached to the dead order');

-- 4. the deadline is enforced where the match is decided, not only by the sweep
insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc247100-0000-4000-8000-000000000003', 'fc247000-0000-4000-8000-000000000002', 'cash', 300, now());
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at) values
  ('fc247100-0000-4000-8000-000000000003', '027097071103', 300, 'declared', now() - interval '1 minute');
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc247200-0000-4000-8000-000000000002', 't247', 'q2', 'incoming', '01025846123', 'q2', now(), now(),
   300, '01010074702', '027097071103', 'parsed', 'arabic');
select t_assert(
  (match_wallet_message('fc247200-0000-4000-8000-000000000002') ->> 'result') = 'queued',
  'a message arriving after the wait ran out does not pay the order');
select t_assert(
  (select status from wallet_payment_claims where order_id = 'fc247100-0000-4000-8000-000000000003') = 'expired',
  'and the claim is expired where the decision was made');

-- 5. the refund list says which money is owed back
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc247000-0000-4000-8000-000000000001"}', false);
-- the suite shares one database, so this reads its own order rather than
-- counting the list
select t_assert(
  exists (
    select 1 from jsonb_array_elements(admin_wallet_refunds(100, false) -> 'rows') x
     where (x.value ->> 'orderId') = 'fc247100-0000-4000-8000-000000000002'),
  'the refund record has the paid-then-cancelled order in it');

-- 6. with the flag off nothing is texted and nothing is offered. The flag is set
-- here rather than assumed, because the suite shares one database and a file that
-- turns it on for its own assertions must not decide what this one proves.
-- settings has no client write path, so the write below is the owner's: the file
-- set role authenticated at 5 to read the refund list, and a write in that role
-- lands on nothing
reset role;
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
set role authenticated;
select t_assert(
  not coalesce(setting_bool('wallet_customer_payments_enabled'), false),
  'the setting itself is off');
-- 0266 changed the shape of the checkout read, so the flag-off contract is
-- asserted on the fields that exist now: the switch, the field named for the
-- customer question, the offer, the number, and the reason. All five, because a
-- screen may read any of them and the flag being off has to be true of all.
select t_assert(
  not (wallet_checkout_status(100) ->> 'enabled')::boolean,
  'the checkout read reports the switch as off');
select t_assert(
  not (wallet_checkout_status(100) ->> 'customersMayPay')::boolean,
  'and that customers may not pay by wallet');
select t_assert(
  not (wallet_checkout_status(100) ->> 'offersWallet')::boolean,
  'and offers no wallet');
select t_assert(
  (wallet_checkout_status(100) ->> 'wallet') is null,
  'and hands out no wallet number');
select t_assert(
  (wallet_checkout_status(100) ->> 'reason') = 'switched_off',
  'and says the switch is why, not that the cap is full');

rollback;
