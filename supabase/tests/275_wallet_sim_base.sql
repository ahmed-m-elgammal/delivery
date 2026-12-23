-- 0275: the SIM number is the phone's own, so 1 is the main wallet and 2 the
-- overflow. Rolls back.
--
-- The number in the payload is the one the gateway publishes (1-3) and the phone
-- sends slotIndex + 1. The reading in 0238 was zero-based, which swapped the two
-- wallets on the fallback path, where the slot is the only attribution there is.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
update settings set value = to_jsonb('01025846999'::text) where key = 'wallet_overflow_number';

-- the reading itself
select t_assert(
  wallet_of_message(null, null, 1::smallint) = '01025846123',
  'SIM 1 is the main wallet');
select t_assert(
  wallet_of_message(null, null, 2::smallint) = '01025846999',
  'SIM 2 is the overflow');
select t_assert(
  wallet_of_message(null, null, 3::smallint) = '01025846123',
  'a third slot is not the overflow: the overflow is the second SIM and nothing else');
select t_assert(
  wallet_of_message(null, null, null::smallint) = '01025846123',
  'no slot at all falls to the main wallet');
select t_assert(
  wallet_of_message(null, null, 0::smallint) = '01025846123',
  'a 0 is unattributed, which is not the overflow either');
-- the order of the locks is unchanged: the message's own words, then the
-- handset's number, then the slot
select t_assert(
  wallet_of_message('01010000001', '01010000002', 2::smallint) = '01010000001',
  'the wallet the message names wins over the handset number and the slot');
select t_assert(
  wallet_of_message(null, '01010000002', 2::smallint) = '01010000002',
  'then the handset number, and only then the slot');

-- and a stored row is attributed by the same reading, through the trigger 0246
-- put on the table
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   sim_number)
values
  ('fc275200-0000-4000-8000-000000000001', 't275', 's1', 'incoming', 'main', now(), now(),
   500, '01010073990', '027097075101', 'parsed', 'arabic', 1),
  ('fc275200-0000-4000-8000-000000000002', 't275', 's2', 'incoming', 'overflow', now(), now(),
   500, '01010073991', '027097075102', 'parsed', 'arabic', 2);

select t_assert(
  (select wallet from inbound_wallet_messages where id = 'fc275200-0000-4000-8000-000000000001')
    = '01025846123',
  'a message that arrived on SIM 1 is credited to the main wallet');
select t_assert(
  (select wallet from inbound_wallet_messages where id = 'fc275200-0000-4000-8000-000000000002')
    = '01025846999',
  'a message that arrived on SIM 2 is credited to the overflow');
select t_assert(
  (select sim_number from inbound_wallet_messages where id = 'fc275200-0000-4000-8000-000000000002')
    = 2,
  'the column still holds the number the phone sent, unchanged');

-- the shipped values go back
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'null'::jsonb where key = 'wallet_overflow_number';
rollback;
