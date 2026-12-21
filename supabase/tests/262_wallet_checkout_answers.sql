-- 0264/0266: the checkout's answers are true, and a customer cannot read the
-- takings. Rolls back.
reset role;
begin;
select set_config('request.jwt.claims', '', true);

insert into auth.users (id) values
  ('fc258000-0000-4000-8000-000000000001'),
  ('fc258000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc258000-0000-4000-8000-000000000001', 'google', true, 'T258 Admin', '01000027401'),
  ('fc258000-0000-4000-8000-000000000002', 'google', true, 'T258 Customer', '01000027402');
insert into user_roles (user_id, role, status) values
  ('fc258000-0000-4000-8000-000000000001', 'admin', 'approved');

create or replace function t_fails_253(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_253(text, text) to authenticated;

-- B. the switch is off, which is how the project ships
-- set here rather than assumed: an earlier file turns the switch on for its own
-- assertions, and this one is about the state the deploy leaves behind
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
select t_as_authenticated('fc258000-0000-4000-8000-000000000002');
select t_assert(
  not (wallet_checkout_status(1000) ->> 'offersWallet')::boolean,
  'with the switch off the checkout offers no wallet, whatever room there is');
select t_assert(
  not (wallet_checkout_status(1000) ->> 'customersMayPay')::boolean,
  'and the field named for the question says no too');
select t_assert(
  (wallet_checkout_status(1000) ->> 'reason') = 'switched_off',
  'and says why, so a screen can tell "off" from "full"');
select t_assert(
  (wallet_checkout_status(1000) ->> 'wallet') is null,
  'and no wallet number is handed out to a customer while it is off');

-- C. a customer cannot read what the wallet has taken
select t_assert(
  t_fails_253($q$select wallet_cap_status()$q$, '42501'),
  'the cap is admin only: a customer asking for the takings is refused');
select t_assert(
  not exists (
    select 1 from jsonb_array_elements(wallet_checkout_status(1000) -> 'wallets') x
     where x.value ? 'dayReceivedPiasters' or x.value ? 'monthRemainingPiasters'),
  'and the checkout tells a customer no totals at all');

reset role;
select set_config('request.jwt.claims', '', true);
-- "room in the wallet" has to be true whatever the project has taken this
-- month, and this section is about the answers a screen reads, not about the
-- cap: the caps are lifted for it and put back at the end of the file
update settings set value = to_jsonb(1000000000) where key = 'wallet_daily_cap';
update settings set value = to_jsonb(1000000000) where key = 'wallet_monthly_cap';
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';
select t_as_authenticated('fc258000-0000-4000-8000-000000000002');
select t_assert(
  (wallet_checkout_status(1000) ->> 'offersWallet')::boolean,
  'with the switch on and room in the wallet it offers the wallet');
select t_assert(
  (wallet_checkout_status(1000) ->> 'wallet') is not null,
  'and names the number to pay');
select t_as_authenticated('fc258000-0000-4000-8000-000000000001');
select t_assert(
  (wallet_checkout_status(1000) -> 'wallets' -> 0) ? 'dayReceivedPiasters',
  'the admin still sees the numbers he needs to run the cap');

-- D. a claim declared again gets a fresh deadline
reset role;
select set_config('request.jwt.claims', '', true);
insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc258100-0000-4000-8000-000000000001', 'fc258000-0000-4000-8000-000000000002', 'cash', 400, now());
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at) values
  ('fc258100-0000-4000-8000-000000000001', '027097075801', 400, 'expired', now() - interval '5 minutes');
select t_as_authenticated('fc258000-0000-4000-8000-000000000002');
select declare_wallet_payment('fc258100-0000-4000-8000-000000000001', '027097075802');
select t_assert(
  (select status from wallet_payment_claims where order_id = 'fc258100-0000-4000-8000-000000000001') = 'declared',
  'declaring again puts the claim back to waiting');
select t_assert(
  (select expires_at from wallet_payment_claims where order_id = 'fc258100-0000-4000-8000-000000000001') > now(),
  'with a deadline that is in the future, not the one that already ran out');
select t_assert(
  (submit_wallet_payment('fc258100-0000-4000-8000-000000000001', '027097075802', 400) ->> 'status') = 'waiting',
  'so the customer who came back is waiting for their money, not told it expired');

-- F. a code that already paid an order answers used, even when the newest copy
-- of the message is an unmatched duplicate
reset role;
select set_config('request.jwt.claims', '', true);
insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc258100-0000-4000-8000-000000000002', 'fc258000-0000-4000-8000-000000000002', 'cash', 600, now()),
  ('fc258100-0000-4000-8000-000000000003', 'fc258000-0000-4000-8000-000000000002', 'cash', 600, now());
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   status, matched_order_id, matched_at, match_kind)
values
  ('fc258200-0000-4000-8000-000000000001', 't258', 'p1', 'incoming', '01027446123', 'p1',
   now() - interval '3 minutes', now() - interval '3 minutes', 600, '01010075801', '027097075810',
   'parsed', 'arabic', 'matched', 'fc258100-0000-4000-8000-000000000002', now(), 'reference');
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc258200-0000-4000-8000-000000000002', 't258', 'p2', 'incoming', '01027446123', 'p2',
   now(), now(), 600, '01010075801', '027097075810', 'parsed', 'arabic');
select t_as_authenticated('fc258000-0000-4000-8000-000000000002');
select t_assert(
  (submit_wallet_payment('fc258100-0000-4000-8000-000000000003', '027097075810', 600) ->> 'status') = 'used',
  'a code that already paid an order answers used, which is what the doc promises');
-- the switch goes back off: the project ships it off, and a later file asserts
-- that, so a file that turns it on is the one that puts it back
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
update settings set value = '6000000'::jsonb where key = 'wallet_daily_cap';
update settings set value = '20000000'::jsonb where key = 'wallet_monthly_cap';
rollback;
