-- 0252: the ledger's total and paging, the attach sheet's candidates, the undo
-- of a dismissal and the retry of a give-up. Rolls back.
--
-- Every assertion is about a rule the screen depends on, not about the shape of
-- the JSON: a page that says how many rows it is not showing, a candidate list
-- that cannot offer an order the attach call would refuse, a dismissal that can
-- be put back, and a send that gave up that can be tried again.
reset role;
begin;
select set_config('request.jwt.claims', '', true);

insert into auth.users (id) values
  ('fc250900-0000-4000-8000-000000000001'),
  ('fc250900-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc250900-0000-4000-8000-000000000001', 'google', true, 'T251 Admin', '01000025101'),
  ('fc250900-0000-4000-8000-000000000002', 'google', true, 'T251 Customer', '01000025102');
insert into user_roles (user_id, role, status) values
  ('fc250900-0000-4000-8000-000000000001', 'admin', 'approved');

-- o1 is the order a 750 message placed a minute ago most likely pays; o2 is the
-- same amount five days earlier. o3 is cancelled, o4 delivered, o5 another
-- amount, o6 already paid by a confirmed claim, o7 already matched to a message.
insert into orders (id, customer_id, payment_method, total_payable, placed_at, derived_status, cancelled_at) values
  ('fc250910-0000-4000-8000-000000000001', 'fc250900-0000-4000-8000-000000000002', 'cash', 750, now() - interval '1 minute', 'placed', null),
  ('fc250910-0000-4000-8000-000000000002', 'fc250900-0000-4000-8000-000000000002', 'cash', 750, now() - interval '5 days', 'placed', null),
  ('fc250910-0000-4000-8000-000000000003', 'fc250900-0000-4000-8000-000000000002', 'cash', 750, now() - interval '2 minutes', 'cancelled', now()),
  ('fc250910-0000-4000-8000-000000000004', 'fc250900-0000-4000-8000-000000000002', 'cash', 750, now() - interval '2 minutes', 'delivered', null),
  ('fc250910-0000-4000-8000-000000000005', 'fc250900-0000-4000-8000-000000000002', 'cash', 900, now() - interval '2 minutes', 'placed', null),
  ('fc250910-0000-4000-8000-000000000006', 'fc250900-0000-4000-8000-000000000002', 'cash', 750, now() - interval '2 minutes', 'placed', null),
  ('fc250910-0000-4000-8000-000000000007', 'fc250900-0000-4000-8000-000000000002', 'cash', 750, now() - interval '2 minutes', 'placed', null);

insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, status,
   matched_order_id, match_kind, dismissed_by, dismissed_reason)
values
  ('fc250920-0000-4000-8000-000000000001', 't251', 'w1', 'incoming', '01025846123', 'raw one', now(), now(),
   750, '01010073990', '027097062001', 'parsed', 'unmatched', null, null, null, null),
  ('fc250920-0000-4000-8000-000000000002', 't251', 'w2', 'incoming', '01025846123', 'raw two', now() - interval '1 hour', now() - interval '1 hour',
   750, '01010073991', '027097062002', 'parsed', 'unmatched', null, null, null, null),
  -- no amount at all: the parser read nothing out of this one
  ('fc250920-0000-4000-8000-000000000003', 't251', 'w3', 'incoming', '01025846123', 'raw three', now() - interval '2 hours', now() - interval '2 hours',
   null, '01010073992', '027097062003', 'unparsed', 'unmatched', null, null, null, null),
  ('fc250920-0000-4000-8000-000000000004', 't251', 'w4', 'incoming', '01025846123', 'raw four', now() - interval '3 hours', now() - interval '3 hours',
   750, '01010073993', '027097062004', 'parsed', 'dismissed', null, null,
   'fc250900-0000-4000-8000-000000000001', 'not ours'),
  ('fc250920-0000-4000-8000-000000000005', 't251', 'w5', 'incoming', '01025846123', 'raw five', now() - interval '4 hours', now() - interval '4 hours',
   750, '01010073994', '027097062005', 'parsed', 'matched',
   'fc250910-0000-4000-8000-000000000007', 'reference', null, null),
  -- the proof behind o6's confirmed claim below: a confirmed claim has to name
  -- the message it was confirmed by, and this is that message
  ('fc250920-0000-4000-8000-000000000006', 't251', 'w6', 'incoming', '01025846123', 'raw six', now() - interval '5 hours', now() - interval '5 hours',
   750, '01010073995', '027097062006', 'parsed', 'matched',
   'fc250910-0000-4000-8000-000000000006', 'reference', null, null);

-- o6 is already paid, and o7 is already matched: neither may be offered
-- the queue row a confirmed claim writes exists only while the wallet is on
-- (0247 gates the trigger on the flag, and it is off by default), so the flag
-- is on for the fixtures below and put back off after them
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';
insert into wallet_payment_claims
  (id, order_id, amount_piasters, status, confirmed_at, inbound_message_id, match_kind)
values ('fc250930-0000-4000-8000-000000000001', 'fc250910-0000-4000-8000-000000000006', 750,
        'confirmed', now(), 'fc250920-0000-4000-8000-000000000006', 'reference');

create or replace function t_fails_251(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_251(text, text) to authenticated;

-- the screen's calls are admin-only
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc250900-0000-4000-8000-000000000002"}', false);
select t_assert(t_fails_251($q$select admin_wallet_inbound(null, 50)$q$, '42501'),
  'a customer cannot read the ledger');
select t_assert(t_fails_251($q$select admin_wallet_order_candidates('fc250920-0000-4000-8000-000000000001')$q$, '42501'),
  'a customer cannot ask what orders a message could pay');
select t_assert(t_fails_251($q$select admin_restore_wallet_message('fc250920-0000-4000-8000-000000000004')$q$, '42501'),
  'a customer cannot put a dismissed message back');
select t_assert(t_fails_251($q$select admin_retry_wallet_sms('fc250930-0000-4000-8000-000000000001')$q$, '42501'),
  'a customer cannot retry a send');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc250900-0000-4000-8000-000000000001"}', false);

-- the ledger says how much it is not showing
select t_assert(
  (admin_wallet_inbound(null, 2, null, 0) ->> 'total')::bigint = (select count(*) from inbound_wallet_messages),
  'the page carries the count of everything the filter matched');
select t_assert(
  jsonb_array_length(admin_wallet_inbound(null, 2, null, 0) -> 'rows') = 2,
  'the limit is the page size');
select t_assert(
  (admin_wallet_inbound(null, 2, null, 0) ->> 'offset')::int = 0
  and (admin_wallet_inbound(null, 2, null, 2) ->> 'offset')::int = 2,
  'the page says where it starts');
select t_assert(
  not exists (
    select 1
      from jsonb_array_elements(admin_wallet_inbound(null, 2, null, 0) -> 'rows') a
      join jsonb_array_elements(admin_wallet_inbound(null, 2, null, 2) -> 'rows') b
        on a ->> 'id' = b ->> 'id'),
  'the second page is not the first page again');
select t_assert(
  (select count(*) from jsonb_array_elements(admin_wallet_inbound('waiting', 300, null, 0) -> 'rows') e
    where e ->> 'id' = 'fc250920-0000-4000-8000-000000000001') = 1
  and (select count(*) from jsonb_array_elements(admin_wallet_inbound('waiting', 300, null, 0) -> 'rows') e
    where e ->> 'id' = 'fc250920-0000-4000-8000-000000000003') = 0,
  'the outcome filter still decides what the page holds');

-- the attach sheet is offered the orders that could actually be this payment
select t_assert(
  (select count(*) from jsonb_array_elements(
     admin_wallet_order_candidates('fc250920-0000-4000-8000-000000000001', 20) -> 'rows') e
    where e ->> 'id' in ('fc250910-0000-4000-8000-000000000001',
                         'fc250910-0000-4000-8000-000000000002')) = 2,
  'both open orders of the same amount are offered');
select t_assert(
  not exists (
    select 1 from jsonb_array_elements(
      admin_wallet_order_candidates('fc250920-0000-4000-8000-000000000001', 20) -> 'rows') e
     where e ->> 'id' in ('fc250910-0000-4000-8000-000000000003',
                          'fc250910-0000-4000-8000-000000000004',
                          'fc250910-0000-4000-8000-000000000005',
                          'fc250910-0000-4000-8000-000000000006',
                          'fc250910-0000-4000-8000-000000000007')),
  'a cancelled, delivered, other-amount, already-paid or already-matched order is never offered');
select t_assert(
  (select min(ord) from jsonb_array_elements(
     admin_wallet_order_candidates('fc250920-0000-4000-8000-000000000001', 20) -> 'rows')
     with ordinality as e(row_json, ord)
    where row_json ->> 'id' = 'fc250910-0000-4000-8000-000000000001')
  <
  (select min(ord) from jsonb_array_elements(
     admin_wallet_order_candidates('fc250920-0000-4000-8000-000000000001', 20) -> 'rows')
     with ordinality as e(row_json, ord)
    where row_json ->> 'id' = 'fc250910-0000-4000-8000-000000000002'),
  'the order placed closest to the message comes first');
-- a message with no amount has nothing to be a candidate for, because a
-- candidate is an order of the same amount. 0270 agrees from the other side: a
-- person may still attach this message, but only by saying what the transfer was
-- for, so the amount is never taken from the order.
select t_assert(
  jsonb_array_length(
    admin_wallet_order_candidates('fc250920-0000-4000-8000-000000000003', 20) -> 'rows') = 0,
  'a message with no amount is offered nothing rather than everything');

-- a wrong dismissal can be undone; a matched message cannot be
select t_assert(
  (admin_restore_wallet_message('fc250920-0000-4000-8000-000000000004') ->> 'ok')::boolean,
  'a dismissed message goes back in the queue');
select t_assert(
  (select status from inbound_wallet_messages where id = 'fc250920-0000-4000-8000-000000000004') = 'unmatched'
  and (select dismissed_by is null and dismissed_reason is null
         from inbound_wallet_messages where id = 'fc250920-0000-4000-8000-000000000004'),
  'the dismissal is cleared with it, not left on an open row');
select t_assert(
  t_fails_251($q$select admin_restore_wallet_message('fc250920-0000-4000-8000-000000000005')$q$, '22023'),
  'a matched message is not restored: that is a refund decision, not an undo');

-- a send that gave up after three attempts can be put back. The row is the one
-- the claim trigger queued (0244), so this reads the outbox the product writes.
-- The function address is cleared first: the retry runs the sweep, and a sweep
-- on a project whose deploy filled the address would post for real from a test.
-- settings has no client write path (0049), so this one line is the owner's:
reset role;
update settings set value = null where key = 'wallet_sms_function_url';
-- the three writes below are fixtures, so they are the owner's: as
-- authenticated, RLS refuses the insert into the queue and the test then
-- asserts against rows that were never written
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, status,
   matched_order_id, match_kind)
values ('fc250920-0000-4000-8000-000000000007', 't251', 'w7', 'incoming', '01025846123',
        'raw seven', now() - interval '5 days', now() - interval '5 days',
        750, '01010073996', '027097062007', 'parsed', 'matched',
        'fc250910-0000-4000-8000-000000000002', 'reference');

insert into wallet_payment_claims
  (id, order_id, amount_piasters, status, confirmed_at, inbound_message_id, match_kind)
values ('fc250930-0000-4000-8000-000000000002', 'fc250910-0000-4000-8000-000000000002', 750,
        'confirmed', now(), 'fc250920-0000-4000-8000-000000000007', 'reference');

update wallet_payment_sms
   set state = 'failed', attempts = 3, last_error = 'gave up after three attempts'
 where claim_id = 'fc250930-0000-4000-8000-000000000001';
update wallet_payment_sms
   set state = 'sent', attempts = 1, sent_at = now()
 where claim_id = 'fc250930-0000-4000-8000-000000000002';
-- back off, so the retry below runs the sweep in the state the deploy leaves it
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc250900-0000-4000-8000-000000000001"}', false);
select t_assert(
  (admin_retry_wallet_sms((select id from wallet_payment_sms
                            where claim_id = 'fc250930-0000-4000-8000-000000000001')) ->> 'state') = 'pending',
  'a failed send goes back in the outbox');
select t_assert(
  (select attempts from wallet_payment_sms
    where claim_id = 'fc250930-0000-4000-8000-000000000001') = 0,
  'its attempts start again, or the sweep would refuse it for having none left');
select t_assert(
  t_fails_251($q$select admin_retry_wallet_sms((select id from wallet_payment_sms where claim_id = 'fc250930-0000-4000-8000-000000000002'))$q$, '22023'),
  'a send that already went out is not sent again');

-- the two wallet settings the screen could not save
select t_assert(
  update_settings('{"wallet_payment_ussd_template": "*5*{number}*{price}#"}'::jsonb) = 1,
  'the USSD template can be saved');
select t_assert(
  t_fails_251($q$select update_settings('{"wallet_payment_ussd_template": "*9*7*#"}'::jsonb)$q$, 'P0001'),
  'a template with no {price} or {number} hole is refused: it would dial the wrong payment');
select t_assert(
  t_fails_251($q$select update_settings('{"wallet_sms_function_url": "not a url"}'::jsonb)$q$, 'P0001'),
  'a value that cannot be posted to is refused');
select t_assert(
  update_settings('{"wallet_sms_function_url": null}'::jsonb) >= 0,
  'the function address can be cleared again, which is the state the deploy starts from');

rollback;
