-- 0280: a claim that stops waiting closes its order, and money that was already
-- sent back pays nothing. Rolls back.
--
-- The first section is the audit's worst finding: the matcher expired a claim
-- and left its order live and marked wallet, so a prepaid order nobody had paid
-- for could be accepted, delivered and settled - record_delivery_ledger pays the
-- vendor and the rider for a prepaid delivery whether the money arrived or not.
-- The second is refunded_at, written since 0262 and read by nothing.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values
  ('fc280000-0000-4000-8000-000000000008'),
  ('fc280000-0000-4000-8000-000000000009');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc280000-0000-4000-8000-000000000008', 'google', true, 'T280 Customer', '01000028008'),
  ('fc280000-0000-4000-8000-000000000009', 'google', true, 'T280 Other', '01000028009');
insert into vendors (id, type_code, slug, name, status) values
  ('fc280100-0000-4000-8000-000000000001', 'restaurant', 't280-shop',
   '{"ar": "مطبخ", "en": "T280 Kitchen"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, prep_time_min, phones) values
  ('fc280200-0000-4000-8000-000000000001', 'fc280100-0000-4000-8000-000000000001',
   'Arish', 'El Arish', 20, array['01111111111']);
insert into items (id, vendor_id, name) values
  ('fc280300-0000-4000-8000-000000000001', 'fc280100-0000-4000-8000-000000000001',
   '{"ar": "طبق", "en": "Dish"}');

-- one order per question, each with one part that is still moving
create or replace function t_order_280(p_order uuid, p_part uuid, p_total bigint)
returns void language plpgsql as $f$
begin
  insert into orders (id, settings_snapshot, customer_id, payment_method, items_total,
                      delivery_fee_total, total_payable, address_line, address_phone, placed_at)
  values (p_order, '{"commission_pct":20}', 'fc280000-0000-4000-8000-000000000008', 'cash',
          p_total, 0, p_total, 'Street 1', '01000028008', now());
  insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                           commission_pct, status_code, fulfilment, delivery_mode)
  values (p_part, p_order, 'fc280100-0000-4000-8000-000000000001',
          'fc280200-0000-4000-8000-000000000001', 'delivery_platform', p_total,
          20, 'placed', 'delivery', 'platform_riders');
  insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total)
  values (p_part, 'fc280300-0000-4000-8000-000000000001', '{"en": "Dish"}', 1, p_total, p_total);
end $f$;

-- A. the matcher is where the deadline is decided, so the order closes there
select t_order_280('fc280400-0000-4000-8000-000000000001',
                   'fc280500-0000-4000-8000-000000000001', 500);
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at)
values ('fc280400-0000-4000-8000-000000000001', '027097080001', 500, 'declared',
        now() - interval '1 minute');
select t_assert(
  (select payment_method from orders where id = 'fc280400-0000-4000-8000-000000000001') = 'wallet',
  'promising the money is what makes the order a wallet order (0260)');
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc280600-0000-4000-8000-000000000001', 't280', 'a1', 'incoming', '01027446123', 'a1',
   now(), now(), 500, '01010028001', '027097080001', 'parsed', 'arabic');

select t_assert(
  (match_wallet_message('fc280600-0000-4000-8000-000000000001') ->> 'why') = 'no_candidate',
  'a transfer arriving after the wait ran out pays nothing');
select t_assert(
  (select status from wallet_payment_claims
    where order_id = 'fc280400-0000-4000-8000-000000000001') = 'expired',
  'the claim is expired where the decision is made');
select t_assert(
  (select cancelled_at from orders where id = 'fc280400-0000-4000-8000-000000000001') is not null,
  'and the order it was holding is cancelled with it, not left live and marked wallet');
select t_assert(
  (select payment_method from orders where id = 'fc280400-0000-4000-8000-000000000001') = 'wallet',
  'the order still records what it was');
select t_assert(
  exists (select 1 from order_events
           where order_id = 'fc280400-0000-4000-8000-000000000001'
             and status_code = 'cancelled' and actor_role = 'system'
             and meta ->> 'source' = 'wallet_payment_timeout'),
  'with the same cancelled event any other wallet timeout writes');
select t_assert(
  (select count(*) from order_items
    where part_id = 'fc280500-0000-4000-8000-000000000001'
      and cancelled_at is not null) = 1,
  'and its line marked cancelled, so the vendor cannot cook an order nobody paid for');
select t_assert(
  (select status_code from order_parts
    where id = 'fc280500-0000-4000-8000-000000000001') = 'cancelled',
  'the part itself is on the cancelled step');

-- B. the sweep is the other place a wait ends, and it closes the order too
select t_order_280('fc280400-0000-4000-8000-000000000002',
                   'fc280500-0000-4000-8000-000000000002', 600);
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at)
values ('fc280400-0000-4000-8000-000000000002', '027097080002', 600, 'declared',
        now() - interval '1 minute');
select t_assert((sweep_wallet_payments() ->> 'cancelled')::int >= 1,
  'the sweep reports the orders it closed, not only the claims it expired');
select t_assert(
  (select status from wallet_payment_claims
    where order_id = 'fc280400-0000-4000-8000-000000000002') = 'expired',
  'the claim that ran out is expired');
select t_assert(
  (select cancelled_at from orders where id = 'fc280400-0000-4000-8000-000000000002') is not null,
  'and its order is cancelled rather than left deliverable');

-- C. money that was sent back is spent: it cannot settle an order
select t_order_280('fc280400-0000-4000-8000-000000000003',
                   'fc280500-0000-4000-8000-000000000003', 700);
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at)
values ('fc280400-0000-4000-8000-000000000003', '027097080003', 700, 'declared',
        now() + interval '10 minutes');
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   refund_owed_at, refunded_at)
values
  ('fc280600-0000-4000-8000-000000000002', 't280', 'a2', 'incoming', '01027446123', 'a2',
   now(), now(), 700, '01010028003', '027097080003', 'parsed', 'arabic',
   now() - interval '1 day', now() - interval '1 hour');

select t_assert(
  (match_wallet_message('fc280600-0000-4000-8000-000000000002') ->> 'why') = 'already_refunded',
  'a transfer the customer already has back cannot pay an order');
select t_assert(
  (select status from wallet_payment_claims
    where order_id = 'fc280400-0000-4000-8000-000000000003') = 'declared',
  'and the claim it would have settled is left waiting');
select t_assert(
  (select cancelled_at from orders where id = 'fc280400-0000-4000-8000-000000000003') is null,
  'with its order untouched: refusing the payment is not cancelling the order');
select t_assert(
  (select status from inbound_wallet_messages
    where id = 'fc280600-0000-4000-8000-000000000002') = 'unmatched',
  'the refunded message stays where it was, not matched');

-- and a transfer that was not refunded still pays, so the guard refuses only
-- what it is meant to
select t_order_280('fc280400-0000-4000-8000-000000000004',
                   'fc280500-0000-4000-8000-000000000004', 800);
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at)
values ('fc280400-0000-4000-8000-000000000004', '027097080004', 800, 'declared',
        now() + interval '10 minutes');
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc280600-0000-4000-8000-000000000003', 't280', 'a3', 'incoming', '01027446123', 'a3',
   now(), now(), 800, '01010028004', '027097080004', 'parsed', 'arabic');
select t_assert(
  (match_wallet_message('fc280600-0000-4000-8000-000000000003') ->> 'result') = 'matched',
  'a live claim and a live transfer still pay each other');
select t_assert(
  (select status from wallet_payment_claims
    where order_id = 'fc280400-0000-4000-8000-000000000004') = 'confirmed',
  'the claim is confirmed, as before');

-- D. money that arrived before the deadline is held, not cancelled: the sweep
-- holds that claim, and the matcher it runs straight afterwards must not undo it
select t_order_280('fc280400-0000-4000-8000-000000000005',
                   'fc280500-0000-4000-8000-000000000005', 400);
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at)
values ('fc280400-0000-4000-8000-000000000005', '027097080005', 400, 'declared',
        now() + interval '10 minutes');
-- a predecessor from the same wallet, then the transfer itself: 1000 + 400 is
-- not the 2000 it says, so the balance does not chain and the row is a person's
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parsed_balance_piasters,
   parse_status, parse_template)
values
  ('fc280600-0000-4000-8000-000000000004', 't280', 'a4', 'incoming', '01027446123', 'a4',
   now() - interval '30 minutes', now() - interval '30 minutes', 100, '01010028005',
   '027097080090', 1000, 'parsed', 'arabic'),
  ('fc280600-0000-4000-8000-000000000005', 't280', 'a5', 'incoming', '01027446123', 'a5',
   now() - interval '20 minutes', now() - interval '20 minutes', 400, '01010028005',
   '027097080005', 2000, 'parsed', 'arabic');
select t_assert(
  (match_wallet_message('fc280600-0000-4000-8000-000000000005') ->> 'why') = 'balance_does_not_chain',
  'a transfer whose balance does not add up is a person''s problem, not a payment');
-- the deadline passes with that transfer still in the queue
update wallet_payment_claims set expires_at = now() - interval '1 minute'
 where order_id = 'fc280400-0000-4000-8000-000000000005';
select t_assert((sweep_wallet_payments() ->> 'held')::int >= 1,
  'the sweep holds the claim: the money arrived before the deadline');
select t_assert(
  (select status from wallet_payment_claims
    where order_id = 'fc280400-0000-4000-8000-000000000005') = 'declared',
  'and the rematch in the same sweep leaves it declared instead of expiring it');
select t_assert(
  (select cancelled_at from orders where id = 'fc280400-0000-4000-8000-000000000005') is null,
  'so the order a customer paid for on time is not cancelled under them');

-- E. an order that is already over and paid is not cancelled by the first run
select t_order_280('fc280400-0000-4000-8000-000000000006',
                   'fc280500-0000-4000-8000-000000000006', 300);
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at)
values ('fc280400-0000-4000-8000-000000000006', '027097080006', 300, 'declared',
        now() - interval '1 minute');
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount)
values ('rider', 'fc280000-0000-4000-8000-000000000008',
        'fc280400-0000-4000-8000-000000000006', 'cash_collected', 300);
select t_assert((sweep_wallet_payments() ->> 'expired')::int >= 1,
  'the sweep still expires the claim that ran out');
select t_assert(
  (select status from wallet_payment_claims
    where order_id = 'fc280400-0000-4000-8000-000000000006') = 'expired',
  'and says so on the claim');
select t_assert(
  (select cancelled_at from orders where id = 'fc280400-0000-4000-8000-000000000006') is null,
  'but an order whose cash is already in the ledger is not cancelled: it is over and paid');

-- F. the hold has an exit: a day past the deadline the claim is over, and the
-- order closes, so nothing waits on a person forever
select t_order_280('fc280400-0000-4000-8000-000000000007',
                   'fc280500-0000-4000-8000-000000000007', 450);
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at)
values ('fc280400-0000-4000-8000-000000000007', '027097080007', 450, 'declared',
        now() - interval '25 hours');
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc280600-0000-4000-8000-000000000006', 't280', 'a6', 'incoming', '01027446123', 'a6',
   now() - interval '26 hours', now() - interval '26 hours', 450, '01010028007',
   '027097080007', 'parsed', 'arabic');
select t_assert(
  not wallet_claim_is_held((select id from wallet_payment_claims
                             where order_id = 'fc280400-0000-4000-8000-000000000007')),
  'a transfer that arrived before the deadline stops holding the claim a day later');
select t_assert((sweep_wallet_payments() ->> 'expired')::int >= 1,
  'so the sweep expires it');
select t_assert(
  (select cancelled_at from orders where id = 'fc280400-0000-4000-8000-000000000007') is not null,
  'and closes the order it was holding, instead of leaving it waiting for a person forever');

-- G. a second copy of a code that already paid cannot hold a claim open either
select t_order_280('fc280400-0000-4000-8000-000000000008',
                   'fc280500-0000-4000-8000-000000000008', 480);
select t_order_280('fc280400-0000-4000-8000-000000000009',
                   'fc280500-0000-4000-8000-000000000009', 480);
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   status, matched_order_id, match_kind, matched_at)
values
  ('fc280600-0000-4000-8000-000000000007', 't280', 'a7', 'incoming', '01027446123', 'a7',
   now() - interval '1 hour', now() - interval '1 hour', 480, '01010028008',
   '027097080008', 'parsed', 'arabic', 'matched',
   'fc280400-0000-4000-8000-000000000008', 'reference', now() - interval '59 minutes');
insert into wallet_payment_claims
  (order_id, declared_reference, amount_piasters, status, expires_at, confirmed_at,
   inbound_message_id, match_kind)
values
  ('fc280400-0000-4000-8000-000000000008', '027097080008', 480, 'confirmed',
   now() + interval '10 minutes', now() - interval '59 minutes',
   'fc280600-0000-4000-8000-000000000007', 'reference');
-- the same SMS again, and a claim on it that has run out
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at)
values ('fc280400-0000-4000-8000-000000000009', '027097080008', 480, 'declared',
        now() - interval '1 minute');
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc280600-0000-4000-8000-000000000008', 't280', 'a8', 'incoming', '01027446123', 'a8',
   now() - interval '2 minutes', now() - interval '2 minutes', 480, '01010028008',
   '027097080008', 'parsed', 'arabic');
select t_assert(
  not wallet_claim_is_held((select id from wallet_payment_claims
                             where order_id = 'fc280400-0000-4000-8000-000000000009')),
  'a copy of a code that already paid another order is not a reason to hold the claim');
select t_assert((sweep_wallet_payments() ->> 'expired')::int >= 1,
  'the sweep expires it');
select t_assert(
  (select cancelled_at from orders where id = 'fc280400-0000-4000-8000-000000000009') is not null,
  'and closes the order, so a duplicate SMS cannot keep an unpaid order alive');

-- the switch goes back off: the project ships it off, and a later file asserts
-- that, so a file that turns it on is the one that puts it back
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
rollback;
