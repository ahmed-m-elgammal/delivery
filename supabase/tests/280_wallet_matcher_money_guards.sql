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
  ('fc280000-0000-4000-8000-000000000001'),
  ('fc280000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc280000-0000-4000-8000-000000000001', 'google', true, 'T280 Customer', '01000028001'),
  ('fc280000-0000-4000-8000-000000000002', 'google', true, 'T280 Other', '01000028002');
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
  values (p_order, '{"commission_pct":20}', 'fc280000-0000-4000-8000-000000000001', 'cash',
          p_total, 0, p_total, 'Street 1', '01000028001', now());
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

-- the switch goes back off: the project ships it off, and a later file asserts
-- that, so a file that turns it on is the one that puts it back
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
rollback;
