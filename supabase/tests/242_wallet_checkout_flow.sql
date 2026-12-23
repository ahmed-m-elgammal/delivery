-- 0242/0243: Ali's checkout flow, from the server's side.
--
-- The customer types a transaction code; the order waits, its price cannot
-- move, the code pays once, and the wait ends in a cancellation. Rolls back.
reset role;
begin;
-- the single-session runner can hand this file the claims the previous test
-- left set
select set_config('request.jwt.claims', '', true);

-- everything the customer sees is behind the flag (0247), and this file tests
-- the customer-facing flow, so the flag is on for it
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values
  ('fc242000-0000-4000-8000-000000000001'),
  ('fc242000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc242000-0000-4000-8000-000000000001', 'google', true, 'T241 Customer', '01000024101'),
  ('fc242000-0000-4000-8000-000000000002', 'google', true, 'T241 Other', '01000024102');

insert into vendors (id, type_code, slug, name, status) values
  ('fc242100-0000-4000-8000-000000000001', 'restaurant', 't241-shop',
   '{"ar": "مطبخ", "en": "T241 Kitchen"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, prep_time_min, phones) values
  ('fc242200-0000-4000-8000-000000000001', 'fc242100-0000-4000-8000-000000000001', 'Arish', 'El Arish', 20,
   array['01111111111']);

insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc242300-0000-4000-8000-000000000001', 'fc242000-0000-4000-8000-000000000001', 'cash', 500, now()),
  ('fc242300-0000-4000-8000-000000000002', 'fc242000-0000-4000-8000-000000000001', 'cash', 500, now()),
  ('fc242300-0000-4000-8000-000000000003', 'fc242000-0000-4000-8000-000000000001', 'cash', 900, now());
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, status_code) values
  ('fc242400-0000-4000-8000-000000000001', 'fc242300-0000-4000-8000-000000000001',
   'fc242100-0000-4000-8000-000000000001', 'fc242200-0000-4000-8000-000000000001',
   'delivery_platform', 'placed'),
  ('fc242400-0000-4000-8000-000000000003', 'fc242300-0000-4000-8000-000000000003',
   'fc242100-0000-4000-8000-000000000001', 'fc242200-0000-4000-8000-000000000001',
   'delivery_platform', 'placed');

create or replace function t_fails_241(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_241(text, text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc242000-0000-4000-8000-000000000001"}', false);

-- nothing has arrived yet: the screen is told to keep asking, and gets a deadline
select t_assert(
  (submit_wallet_payment('fc242300-0000-4000-8000-000000000001', '027097061350', 500) ->> 'status') = 'waiting',
  'a code we hold no message for is a wait, not a failure');
select t_assert(
  (select expires_at from wallet_payment_claims where order_id = 'fc242300-0000-4000-8000-000000000001')
  > now(),
  'and the claim carries a deadline');

-- the price the client sends has to be the order's own total
select t_assert(
  (submit_wallet_payment('fc242300-0000-4000-8000-000000000001', '027097061350', 400) ->> 'status') = 'mismatch',
  'a price that is not the order total is a mismatch, not a payment');

-- the price cannot move while the customer is paying it, whoever moves it
reset role;
select t_assert(
  t_fails_241($q$update orders set total_payable = 400 where id = 'fc242300-0000-4000-8000-000000000001'$q$, '23514'),
  'the total is locked while a claim is waiting');
-- and nobody moves the order on before the money is proven
select t_assert(
  t_fails_241($q$update order_parts set status_code = 'accepted'
                where id = 'fc242400-0000-4000-8000-000000000001'$q$, '23514'),
  'the vendor cannot accept an order nobody has paid for');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc242000-0000-4000-8000-000000000001"}', false);

-- the message lands, and the same call now answers paid
reset role;
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, sender_id, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parsed_balance_piasters, parse_status)
values
  ('fc242500-0000-4000-8000-000000000001', 'dev', 'p1', 'incoming', '01025842424', 'VodafoneCash',
   'raw one', now(), now(), 500, '01010073990', '027097061350', 507, 'parsed');
select t_assert(
  wallet_balance_chain('fc242500-0000-4000-8000-000000000001') = 'unknown',
  'this is the first message on this wallet, so the chain is unknown and not broken');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc242000-0000-4000-8000-000000000001"}', false);
select t_assert(
  (submit_wallet_payment('fc242300-0000-4000-8000-000000000001', '027097061350', 500) ->> 'status') = 'paid',
  'the code that arrived pays the order');
select t_assert(
  (select status from wallet_payment_claims where order_id = 'fc242300-0000-4000-8000-000000000001') = 'confirmed',
  'and the claim is confirmed');

-- the same code on a second order is not a second payment
select t_assert(
  (submit_wallet_payment('fc242300-0000-4000-8000-000000000002', '027097061350', 500) ->> 'status') = 'used',
  'a code that already paid an order cannot pay another');

-- a code whose message says a different amount is a mismatch
reset role;
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, sender_id, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parsed_balance_piasters, parse_status)
values
  ('fc242500-0000-4000-8000-000000000002', 'dev', 'p2', 'incoming', '01025842424', 'VodafoneCash',
   'raw two', now(), now(), 500, '01010073991', '027097061351', 1207, 'parsed');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc242000-0000-4000-8000-000000000001"}', false);
select t_assert(
  (submit_wallet_payment('fc242300-0000-4000-8000-000000000003', '027097061351', 900) ->> 'status') = 'mismatch',
  'a message for less than the order is a mismatch');

-- a stranger cannot submit a payment on somebody else's order
select set_config('request.jwt.claims', '{"sub":"fc242000-0000-4000-8000-000000000002"}', false);
select t_assert(
  t_fails_241($q$select submit_wallet_payment('fc242300-0000-4000-8000-000000000003', '027097061352', 900)$q$, '42501'),
  'a stranger cannot pay an order that is not theirs');

-- the wait runs out: the claim expires and the order is cancelled
reset role;
select set_config('request.jwt.claims', '', true);
update wallet_payment_claims set expires_at = now() - interval '1 minute'
 where order_id = 'fc242300-0000-4000-8000-000000000003';
-- the count is taken here rather than assumed to be one: the suite is one
-- transaction on the project, and a claim an earlier file left past its
-- deadline is expired by the same sweep
create temp table t242_stale on commit drop as
  select count(*) as n from wallet_payment_claims
   where status = 'declared' and expires_at <= now();
select t_assert((sweep_wallet_payments() ->> 'expired')::int = (select n from t242_stale),
  'the sweep expires the claim that ran out');
select t_assert(
  (select status from wallet_payment_claims where order_id = 'fc242300-0000-4000-8000-000000000003') = 'expired',
  'and says so on the claim');
select t_assert(
  (select cancelled_at from orders where id = 'fc242300-0000-4000-8000-000000000003') is not null,
  'the order it belonged to is cancelled');
select t_assert(
  exists (select 1 from order_events
           where order_id = 'fc242300-0000-4000-8000-000000000003' and status_code = 'cancelled'
             and meta ->> 'source' = 'wallet_payment_timeout'),
  'with the same cancelled event any other cancellation writes');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc242000-0000-4000-8000-000000000001"}', false);
select t_assert(
  (submit_wallet_payment('fc242300-0000-4000-8000-000000000003', '027097061351', 900) ->> 'status') = 'expired',
  'and the screen is told it expired rather than left polling');

-- one SMS to the customer, queued by the confirmation itself, once, and only
-- while the customer-facing flag is on (0247)
reset role;
select set_config('request.jwt.claims', '', true);
select t_assert(
  (select count(*) from wallet_payment_sms where order_id = 'fc242300-0000-4000-8000-000000000001') = 1,
  'a confirmed payment queues one message to the customer');
select t_assert(
  not exists (select 1 from wallet_payment_sms where order_id = 'fc242300-0000-4000-8000-000000000002'),
  'an order nobody paid for is not texted');
update wallet_payment_claims set status = 'confirmed', confirmed_at = now()
 where order_id = 'fc242300-0000-4000-8000-000000000001';
select t_assert(
  (select count(*) from wallet_payment_sms where order_id = 'fc242300-0000-4000-8000-000000000001') = 1,
  'a second confirmation does not queue a second message');

-- the flag is global and the whole suite runs in one transaction, so this file
-- puts it back where it found it: every file after it reads the default
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';

rollback;
