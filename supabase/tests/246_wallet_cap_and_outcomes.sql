-- 0246: the ledger's outcome, and the thin cap. Rolls back.
--
-- The whole suite shares one database, so nothing here asserts an absolute
-- total from a function that reads the table: the cap is checked by the
-- difference it moves by, and every row assertion names its own fixture ids.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
-- the checkout only offers a wallet while the switch is on (0247, 0254), and
-- this file is about what the checkout offers, so it is on here
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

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

-- what the cap already holds before this file adds anything: everything below
-- is measured against these, because the table is shared
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc246000-0000-4000-8000-000000000001"}', false);
create temp table t246_base on commit drop as
  select (wallet_cap_status('01025846123') ->> 'dayReceivedPiasters')::bigint as main_day,
         (wallet_cap_status('01025846999') ->> 'dayReceivedPiasters')::bigint as over_day;

-- four messages, one per outcome: matched, duplicate, waiting, unreadable
reset role;
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template, status, matched_order_id, matched_at, match_kind)
values
  ('fc246200-0000-4000-8000-000000000001', 't246', 'c1', 'incoming', '01025846123', 'one', now(), now(),
   500, '01010073990', '027097069101', 'parsed', 'arabic', 'matched',
   'fc246100-0000-4000-8000-000000000001', now(), 'reference');
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc246200-0000-4000-8000-000000000002', 't246', 'c2', 'incoming', '01025846123', 'two', now(), now(),
   500, '01010073990', '027097069101', 'parsed', 'arabic'),
  ('fc246200-0000-4000-8000-000000000003', 't246', 'c3', 'incoming', '01025846123', 'three', now(), now(),
   700, '01010073991', '027097069102', 'parsed', 'arabic'),
  ('fc246200-0000-4000-8000-000000000004', 't246', 'c4', 'unknown', null, 'four', now(), now(),
   null, null, null, 'unparsed', 'unknown');
set role authenticated;

select t_assert(
  (select outcome from jsonb_to_recordset(admin_wallet_inbound('matched', 100) -> 'rows') as x(id uuid, outcome text)
    where x.id = 'fc246200-0000-4000-8000-000000000001') = 'matched',
  'the matched filter returns the row that paid an order');
select t_assert(
  (select outcome from jsonb_to_recordset(admin_wallet_inbound('duplicate', 100) -> 'rows') as x(id uuid, outcome text)
    where x.id = 'fc246200-0000-4000-8000-000000000002') = 'duplicate',
  'a second message with the same code is a duplicate');
select t_assert(
  (select outcome from jsonb_to_recordset(admin_wallet_inbound('waiting', 100) -> 'rows') as x(id uuid, outcome text)
    where x.id = 'fc246200-0000-4000-8000-000000000003') = 'waiting',
  'a readable payment nobody claimed is waiting');
select t_assert(
  (select outcome from jsonb_to_recordset(admin_wallet_inbound('unmatched', 100) -> 'rows') as x(id uuid, outcome text, template text)
    where x.id = 'fc246200-0000-4000-8000-000000000004') = 'unmatched',
  'a message nobody could read is unmatched');
select t_assert(
  (select template from jsonb_to_recordset(admin_wallet_inbound('unmatched', 100) -> 'rows') as x(id uuid, outcome text, template text)
    where x.id = 'fc246200-0000-4000-8000-000000000004') = 'unknown',
  'and it says which reader read it, or that none did');
select t_assert(
  (select count(*) from jsonb_to_recordset(admin_wallet_inbound(null, 100) -> 'rows') as x(id uuid, wallet text)
    where x.id in ('fc246200-0000-4000-8000-000000000001', 'fc246200-0000-4000-8000-000000000002',
                   'fc246200-0000-4000-8000-000000000003', 'fc246200-0000-4000-8000-000000000004')) = 4,
  'no filter is every row of ours');
select t_assert(
  (select bool_and(wallet = '01025846123') from jsonb_to_recordset(admin_wallet_inbound(null, 100) -> 'rows') as x(id uuid, wallet text)
    where x.id in ('fc246200-0000-4000-8000-000000000001', 'fc246200-0000-4000-8000-000000000003')),
  'every row names the wallet the money reached');

-- the cap, by the difference it moved by: 500 matched, 500 duplicate and 700
-- waiting all arrived, the unreadable one carries no amount
select t_assert(
  (wallet_cap_status('01025846123') ->> 'dayReceivedPiasters')::bigint
    - (select main_day from t246_base) = 1700,
  'every incoming amount counts toward the cap, matched or not');
select t_assert(
  (wallet_cap_status() ->> 'dayCapPiasters')::bigint = 6000000,
  'the daily cap is the setting, not a constant');
-- the headroom is a property of the wallet, whatever it already held: exactly
-- the remaining room is accepted and one piastre more is not
select t_assert(
  (wallet_cap_status(null, (wallet_cap_status() ->> 'dayRemainingPiasters')::bigint) ->> 'acceptsAmount')::boolean,
  'a payment that fits the remaining room is accepted');
select t_assert(
  not (wallet_cap_status(null, (wallet_cap_status() ->> 'dayRemainingPiasters')::bigint + 1) ->> 'acceptsAmount')::boolean,
  'one piastre more than the remaining room is refused');

-- two SIMs, one handset: the overflow number, and the English message that
-- names no wallet falls to the handset number or the slot
reset role;
update settings set value = to_jsonb('01025846999'::text) where key = 'wallet_overflow_number';
insert into inbound_wallet_messages
  (device_id, message_id, kind, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   sim_number, recipient_wallet)
values
  ('t246', 'c11', 'incoming', 'e1', now(), now(),
   300, '01010073992', '027097069103', 'parsed', 'english', 1, '01025846999'),
  ('t246', 'c12', 'incoming', 'e2', now(), now(),
   200, '01010073993', '027097069104', 'parsed', 'english', null, null);
set role authenticated;

select t_assert(
  (wallet_cap_status('01025846999') ->> 'dayReceivedPiasters')::bigint
    - (select over_day from t246_base) = 300,
  'the second wallet has its own day total');
select t_assert(
  (wallet_cap_status('01025846123') ->> 'dayReceivedPiasters')::bigint
    - (select main_day from t246_base) = 1900,
  'and the first is not credited with the second SIM money');
select t_assert(
  (wallet_cap_status() ->> 'wallet') = '01025846123',
  'a message with neither number nor slot falls to the main wallet');

-- with room in both wallets the first in the overflow order is offered
reset role;
update settings set value = to_jsonb(9000000) where key = 'wallet_daily_cap';
set role authenticated;
select t_assert(
  (wallet_checkout_status(1000) ->> 'wallet') = '01025846123',
  'with room in both wallets checkout offers the first');

-- fill the first wallet for the day by putting the cap exactly on its total
reset role;
insert into inbound_wallet_messages
  (device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('t246', 'c13', 'incoming', '01025846123', 'big', now(), now(),
   5998000, '01010073994', '027097069105', 'parsed', 'arabic');
set role authenticated;
create temp table t246_main_full on commit drop as
  select (wallet_cap_status('01025846123') ->> 'dayReceivedPiasters')::bigint as total;
reset role;
update settings set value = (select to_jsonb(total) from t246_main_full) where key = 'wallet_daily_cap';
set role authenticated;

select t_assert(
  not (wallet_cap_status('01025846123', 1) ->> 'acceptsAmount')::boolean,
  'a wallet exactly at its cap takes nothing more');
select t_assert(
  (wallet_checkout_status(1000) ->> 'wallet') = '01025846999',
  'when the first wallet is full the second is offered');
select t_assert(
  (wallet_checkout_status(1000) ->> 'offersWallet')::boolean,
  'and wallet payment is still offered');

-- now the second wallet is full too: the cap is put on the second's total, which
-- is below the first's, so neither can take anything
reset role;
update settings set value = to_jsonb(300) where key = 'wallet_daily_cap';
set role authenticated;
select t_assert(
  not (wallet_checkout_status(1000) ->> 'offersWallet')::boolean,
  'with both wallets full checkout offers no wallet at all');
select t_assert(
  (wallet_checkout_status(1000) ->> 'reason') = 'both_full_for_day',
  'and says the day is the limit, so the caller falls back to cash on delivery');

-- the cap follows the setting when Ali changes it
reset role;
update settings set value = to_jsonb(2000) where key = 'wallet_daily_cap';
set role authenticated;
select t_assert(
  not (wallet_cap_status(null, 400) ->> 'acceptsAmount')::boolean,
  'the cap Ali sets is the cap that is applied');

-- the month is the long one. The main wallet's month is full and the overflow's
-- is not, which is neither of the two "both" answers and has its own reason.
-- the day cap is put below the overflow's own total, so neither wallet can take
-- anything and the month is what is left to report
reset role;
update settings set value = to_jsonb(200) where key = 'wallet_daily_cap';
update settings set value = to_jsonb(2000) where key = 'wallet_monthly_cap';
set role authenticated;
select t_assert(
  (wallet_checkout_status(1000) ->> 'reason') = 'one_out_for_month',
  'one wallet out for the month and the other out for the day says so');

-- and when the month is full on both, the reason is the month
reset role;
update settings set value = to_jsonb(200) where key = 'wallet_monthly_cap';
set role authenticated;
select t_assert(
  (wallet_checkout_status(1000) ->> 'reason') = 'both_full_for_month',
  'a full month is reported as the month, not the day');

-- the sender's own copy of a transfer out of their wallet is evidence, not a
-- payment: it must never sit in the queue waiting for an admin
reset role;
insert into inbound_wallet_messages
  (device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('t246', 'c21', 'outgoing', null, 'sent', now(), now(),
   900, '01010073996', '027097069107', 'parsed', 'arabic'),
  ('t246', 'c22', 'incoming', '01099999999', 'elsewhere', now(), now(),
   400, '01010073997', '027097069108', 'parsed', 'arabic');
set role authenticated;

select t_assert(
  (select outcome from jsonb_to_recordset(admin_wallet_inbound(null, 100) -> 'rows') as x(id uuid, outcome text)
    where x.id = (select id from inbound_wallet_messages where device_id = 't246' and message_id = 'c21')) = 'outgoing',
  'an outgoing message has its own outcome and is not queued');
select t_assert(
  (select (q.value ->> 'walletUnconfigured')::boolean
     from jsonb_array_elements(admin_wallet_inbound(null, 100) -> 'rows') q
    where (q.value ->> 'id') = (select id::text from inbound_wallet_messages where device_id = 't246' and message_id = 'c22')),
  'a message naming a wallet that is not configured is flagged');

-- one call for a batch of stored messages, the way the webhook asks. It is the
-- service role's function, so this reads it the way the webhook runs.
reset role;
select t_assert(
  jsonb_array_length(match_wallet_messages(array[]::uuid[]) -> 'decisions') = 0,
  'a batch of no messages decides nothing');
set role authenticated;

-- and one piastre over the cap is refused even when the amount is tiny
select t_assert(
  not (wallet_cap_status('01025846123', 1) ->> 'acceptsAmount')::boolean,
  'one piastre over the cap is refused');

-- the switch goes back off: the project ships it off, and a later file asserts
-- that, so a file that turns it on is the one that puts it back
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '6000000'::jsonb where key = 'wallet_daily_cap';
update settings set value = '20000000'::jsonb where key = 'wallet_monthly_cap';
update settings set value = 'null'::jsonb where key = 'wallet_overflow_number';
rollback;
