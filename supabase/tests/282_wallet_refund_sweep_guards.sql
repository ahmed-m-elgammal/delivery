-- 0282: the refund sweep stops calling a second copy of an SMS money owed back,
-- and stops taking a queued message off a person's desk. Rolls back.
--
-- 0274's sweep called wallet_message_refund_owed for every unmatched message
-- older than the wait. That function's own comment says a message queued for a
-- person is not a refund yet, and its body never checked it, so the refund list
-- filled with rows Ali did not owe: a duplicate copy of a transfer whose first
-- copy already paid an order, and transfers the matcher had left for a person.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values
  ('fc282000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc282000-0000-4000-8000-000000000001', 'google', true, 'T282 Customer', '01000028201');
insert into vendors (id, type_code, slug, name, status) values
  ('fc282100-0000-4000-8000-000000000001', 'restaurant', 't282-shop',
   '{"ar": "مطبخ", "en": "T282 Kitchen"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, prep_time_min, phones) values
  ('fc282200-0000-4000-8000-000000000001', 'fc282100-0000-4000-8000-000000000001',
   'Arish', 'El Arish', 20, array['01111111111']);
insert into items (id, vendor_id, name) values
  ('fc282300-0000-4000-8000-000000000001', 'fc282100-0000-4000-8000-000000000001',
   '{"ar": "طبق", "en": "Dish"}');

create or replace function t_order_282(p_order uuid, p_part uuid, p_total bigint)
returns void language plpgsql as $f$
begin
  insert into orders (id, settings_snapshot, customer_id, payment_method, items_total,
                      delivery_fee_total, total_payable, address_line, address_phone, placed_at)
  values (p_order, '{"commission_pct":20}', 'fc282000-0000-4000-8000-000000000001', 'cash',
          p_total, 0, p_total, 'Street 1', '01000028201', now());
  insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                           commission_pct, status_code, fulfilment, delivery_mode)
  values (p_part, p_order, 'fc282100-0000-4000-8000-000000000001',
          'fc282200-0000-4000-8000-000000000001', 'delivery_platform', p_total,
          20, 'placed', 'delivery', 'platform_riders');
  insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total)
  values (p_part, 'fc282300-0000-4000-8000-000000000001', '{"en": "Dish"}', 1, p_total, p_total);
end $f$;

-- 1. a second copy of an SMS whose first copy already paid an order
select t_order_282('fc282400-0000-4000-8000-000000000001',
                   'fc282500-0000-4000-8000-000000000001', 500);
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   status, matched_order_id, match_kind, matched_at)
values
  ('fc282600-0000-4000-8000-000000000001', 't282', 'd1', 'incoming', '01027446123', 'd1',
   now() - interval '40 minutes', now() - interval '40 minutes', 500, '01010028201',
   '027097082001', 'parsed', 'arabic', 'matched',
   'fc282400-0000-4000-8000-000000000001', 'reference', now() - interval '39 minutes');
insert into wallet_payment_claims
  (order_id, declared_reference, amount_piasters, status, expires_at, confirmed_at,
   inbound_message_id, match_kind)
values
  ('fc282400-0000-4000-8000-000000000001', '027097082001', 500, 'confirmed',
   now() + interval '10 minutes', now() - interval '39 minutes',
   'fc282600-0000-4000-8000-000000000001', 'reference');
-- the same SMS again, a fresh message id, a day later in the queue
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc282600-0000-4000-8000-000000000002', 't282', 'd2', 'incoming', '01027446123', 'd2',
   now() - interval '30 minutes', now() - interval '30 minutes', 500, '01010028201',
   '027097082001', 'parsed', 'arabic');

select t_assert(
  not wallet_message_refund_owed('fc282600-0000-4000-8000-000000000002'),
  'a duplicate copy of a transfer that already paid is not money owed back');
select t_assert(
  (select refund_owed_at from inbound_wallet_messages
    where id = 'fc282600-0000-4000-8000-000000000002') is null,
  'and nothing is flagged on it');

-- 2. a message the matcher left for a person: two orders claim the same code
select t_order_282('fc282400-0000-4000-8000-000000000002',
                   'fc282500-0000-4000-8000-000000000002', 700);
select t_order_282('fc282400-0000-4000-8000-000000000003',
                   'fc282500-0000-4000-8000-000000000003', 700);
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at)
values
  ('fc282400-0000-4000-8000-000000000002', '027097082002', 700, 'declared', now() + interval '10 minutes'),
  ('fc282400-0000-4000-8000-000000000003', '027097082002', 700, 'declared', now() + interval '10 minutes');
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc282600-0000-4000-8000-000000000003', 't282', 'd3', 'incoming', '01027446123', 'd3',
   now() - interval '30 minutes', now() - interval '30 minutes', 700, '01010028202',
   '027097082002', 'parsed', 'arabic');

select t_assert(
  (match_wallet_message('fc282600-0000-4000-8000-000000000003') ->> 'why') = 'several_orders_claim_this_reference',
  'two live claims on one code is a question for a person');
select t_assert(
  not wallet_message_refund_owed('fc282600-0000-4000-8000-000000000003'),
  'and it is not money owed back while a live claim could still take it');
select t_assert(
  (select refund_owed_at from inbound_wallet_messages
    where id = 'fc282600-0000-4000-8000-000000000003') is null,
  'so it stays on the queue, not on the refund list');

-- 3. the late payment is still a refund, and still names its order
select t_order_282('fc282400-0000-4000-8000-000000000004',
                   'fc282500-0000-4000-8000-000000000004', 900);
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at)
values ('fc282400-0000-4000-8000-000000000004', '027097082003', 900, 'expired',
        now() - interval '20 minutes');
update orders set cancelled_at = now(), cancel_reason = 'wallet payment did not arrive in time'
 where id = 'fc282400-0000-4000-8000-000000000004';
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc282600-0000-4000-8000-000000000004', 't282', 'd4', 'incoming', '01027446123', 'd4',
   now() - interval '30 minutes', now() - interval '30 minutes', 900, '01010028203',
   '027097082003', 'parsed', 'arabic');
select t_assert(
  wallet_message_refund_owed('fc282600-0000-4000-8000-000000000004'),
  'a transfer that names an order that is over is money Ali owes back');
select t_assert(
  (select refund_order_id from inbound_wallet_messages
    where id = 'fc282600-0000-4000-8000-000000000004') = 'fc282400-0000-4000-8000-000000000004',
  'and it says which order it was meant for');

-- 4. and the sweep is what the customer meets: one run, and only the money that
-- really is owed back is flagged
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc282600-0000-4000-8000-000000000005', 't282', 'd5', 'incoming', '01027446123', 'd5',
   now() - interval '30 minutes', now() - interval '30 minutes', 300, '01010028204',
   '027097082004', 'parsed', 'arabic');
create temp table t282_sweep on commit drop as select sweep_wallet_payments() as out;
select t_assert((select (out ->> 'expired') is not null from t282_sweep),
  'the sweep runs');
select t_assert(
  (select refund_owed_at from inbound_wallet_messages
    where id = 'fc282600-0000-4000-8000-000000000002') is null,
  'after the sweep the duplicate copy is still not on the refund list');
select t_assert(
  (select refund_owed_at from inbound_wallet_messages
    where id = 'fc282600-0000-4000-8000-000000000003') is null,
  'nor is the message a person is holding');
select t_assert(
  (select refund_owed_at from inbound_wallet_messages
    where id = 'fc282600-0000-4000-8000-000000000005') is not null,
  'while a transfer that no order can take is flagged');

update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
rollback;
