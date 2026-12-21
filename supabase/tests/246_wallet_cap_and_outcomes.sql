-- 0246: the ledger's outcome, and the thin cap. Rolls back.
reset role;
begin;
select set_config('request.jwt.claims', '', true);

insert into auth.users (id) values
  ('fc246000-0000-4000-8000-000000000001'),
  ('fc246000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc246000-0000-4000-8000-000000000001', 'google', true, 'T246 Admin', '01000024601'),
  ('fc246000-0000-4000-8000-000000000002', 'google', true, 'T246 Customer', '01000024602');
insert into user_roles (user_id, role, status) values
  ('fc246000-0000-4000-8000-000000000001', 'admin', 'approved');

insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc246100-0000-4000-8000-000000000001', 'fc246000-0000-4000-8000-000000000002', 'cash', 500, now());

insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template, status, matched_order_id, matched_at, match_kind)
values
  ('fc246200-0000-4000-8000-000000000001', 'dev', 'c1', 'incoming', '01025846123', 'one', now(), now(),
   500, '01010073990', '027097061350', 'parsed', 'arabic', 'matched',
   'fc246100-0000-4000-8000-000000000001', now(), 'reference');
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc246200-0000-4000-8000-000000000002', 'dev', 'c2', 'incoming', '01025846123', 'two', now(), now(),
   500, '01010073990', '027097061350', 'parsed', 'arabic'),
  ('fc246200-0000-4000-8000-000000000003', 'dev', 'c3', 'incoming', '01025846123', 'three', now(), now(),
   700, '01010073991', '027097061351', 'parsed', 'arabic'),
  ('fc246200-0000-4000-8000-000000000004', 'dev', 'c4', 'unknown', null, 'four', now(), now(),
   null, null, null, 'unparsed', 'unknown');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc246000-0000-4000-8000-000000000001"}', false);

select t_assert(
  (select bool_and(outcome = 'matched') from jsonb_to_recordset(admin_wallet_inbound('matched', 100) -> 'rows') as x(outcome text)),
  'the matched filter returns only matched rows');
select t_assert(
  (select bool_and(outcome = 'duplicate') from jsonb_to_recordset(admin_wallet_inbound('duplicate', 100) -> 'rows') as x(outcome text)),
  'a second message with the same code is a duplicate');
select t_assert(
  (select bool_and(outcome = 'waiting') from jsonb_to_recordset(admin_wallet_inbound('waiting', 100) -> 'rows') as x(outcome text)),
  'a readable payment nobody claimed is waiting');
select t_assert(
  (select bool_and(outcome = 'unmatched') from jsonb_to_recordset(admin_wallet_inbound('unmatched', 100) -> 'rows') as x(outcome text)),
  'a message nobody could read is unmatched');
select t_assert(
  (select bool_and(template = 'unknown') from jsonb_to_recordset(admin_wallet_inbound('unmatched', 100) -> 'rows') as x(template text)),
  'and it says which reader read it, or that none did');
select t_assert(
  (select count(*) from jsonb_to_recordset(admin_wallet_inbound(null, 100) -> 'rows') as x(id uuid)) = 4,
  'no filter is every row');
select t_assert(
  (select bool_and(wallet = '01025846123') from jsonb_to_recordset(admin_wallet_inbound(null, 100) -> 'rows') as x(wallet text)),
  'every row names the wallet the money reached');

select t_assert(
  (wallet_cap_status() ->> 'dayReceivedPiasters')::bigint = 1700,
  'every incoming amount counts toward the cap, matched or not');
select t_assert(
  (wallet_cap_status() ->> 'dayCapPiasters')::bigint = 6000000,
  'the daily cap is the setting, not a constant');
select t_assert(
  (wallet_cap_status(null, 1000000) ->> 'acceptsAmount')::boolean,
  'a small payment is still accepted');
select t_assert(
  not (wallet_cap_status(null, 6000000) ->> 'acceptsAmount')::boolean,
  'a payment that would pass the cap is refused before it is sent');

reset role;
update settings set value = to_jsonb('01025846999'::text) where key = 'wallet_overflow_number';
insert into inbound_wallet_messages
  (device_id, message_id, kind, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   sim_number, recipient_wallet)
values
  ('dev', 'c11', 'incoming', 'e1', now(), now(),
   300, '01010073992', '027097061361', 'parsed', 'english', 1, '01025846999'),
  ('dev', 'c12', 'incoming', 'e2', now(), now(),
   200, '01010073993', '027097061362', 'parsed', 'english', null, null);
set role authenticated;

select t_assert(
  (wallet_cap_status('01025846999') ->> 'dayReceivedPiasters')::bigint = 300,
  'the second wallet has its own day total');
select t_assert(
  (wallet_cap_status('01025846123') ->> 'dayReceivedPiasters')::bigint = 1900,
  'and the first is not credited with the second SIM money');
select t_assert(
  (wallet_cap_status() ->> 'wallet') = '01025846123',
  'a message with neither number nor slot falls to the main wallet');
select t_assert(
  (wallet_checkout_status(1000) ->> 'wallet') = '01025846123',
  'with room in the first wallet, checkout offers the first');

reset role;
insert into inbound_wallet_messages
  (device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('dev', 'c13', 'incoming', '01025846123', 'big', now(), now(),
   5998000, '01010073994', '027097061363', 'parsed', 'arabic');
set role authenticated;

select t_assert(
  (wallet_checkout_status(1000) ->> 'wallet') = '01025846999',
  'when the first wallet is full the second is offered');
select t_assert(
  (wallet_checkout_status(1000) ->> 'offersWallet')::boolean,
  'and wallet payment is still offered');

reset role;
insert into inbound_wallet_messages
  (device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('dev', 'c14', 'incoming', '01025846999', 'big2', now(), now(),
   5999700, '01010073995', '027097061364', 'parsed', 'arabic');
set role authenticated;

select t_assert(
  not (wallet_checkout_status(1000) ->> 'offersWallet')::boolean,
  'with both wallets full checkout offers no wallet at all');
select t_assert(
  (wallet_checkout_status(1000) ->> 'reason') = 'both_full_for_day',
  'and says the day is the limit, so the caller falls back to cash on delivery');

reset role;
update settings set value = to_jsonb(2000) where key = 'wallet_daily_cap';
set role authenticated;
select t_assert(
  not (wallet_cap_status(null, 400) ->> 'acceptsAmount')::boolean,
  'the cap Ali sets is the cap that is applied');

-- the month is the long one: when it is what stopped him, the reason says so
reset role;
update settings set value = to_jsonb(2000) where key = 'wallet_monthly_cap';
set role authenticated;
select t_assert(
  (wallet_checkout_status(1000) ->> 'reason') = 'both_full_for_month',
  'a full month is reported as the month, not the day');

rollback;
