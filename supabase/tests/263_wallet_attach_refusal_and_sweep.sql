-- 0270/0272/0274: the three money paths the reviewer proved by hand.
-- Rolls back.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values
  ('fc259000-0000-4000-8000-000000000001'),
  ('fc259000-0000-4000-8000-000000000002'),
  ('fc259000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc259000-0000-4000-8000-000000000001', 'google', true, 'T259 Admin', '01000025901'),
  ('fc259000-0000-4000-8000-000000000002', 'google', true, 'T259 Customer', '01000025902'),
  ('fc259000-0000-4000-8000-000000000003', 'google', true, 'T259 Rider', '01000025903');
insert into user_roles (user_id, role, status) values
  ('fc259000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fc259000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id) values ('fc259000-0000-4000-8000-000000000003');
insert into vendors (id, type_code, slug, name, status) values
  ('fc259100-0000-4000-8000-000000000001', 'restaurant', 't259-shop',
   '{"ar": "مطبخ", "en": "T259 Kitchen"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fc259200-0000-4000-8000-000000000001', 'fc259100-0000-4000-8000-000000000001',
   '{"ar": "فرع", "en": "Branch"}', '{"ar": "شارع", "en": "Street"}', array['01000000009']);
insert into items (id, vendor_id, name, needs_preparation) values
  ('fc259300-0000-4000-8000-000000000001', 'fc259100-0000-4000-8000-000000000001',
   '{"en": "Platter"}', true);

create or replace function t_fails_259(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_259(text, text) to authenticated;

-- one order per question, all at the door, all with the same 8000 of food
create or replace function t_order_259(p_order uuid, p_part uuid, p_method text)
returns void language plpgsql as $f$
begin
  insert into orders (id, settings_snapshot, customer_id, payment_method, items_total,
                      delivery_fee_total, total_payable, address_line, address_phone, placed_at)
  values (p_order, '{"commission_pct":20}', 'fc259000-0000-4000-8000-000000000002', p_method,
          8000, 2500, 10500, 'Street 1', '01000025902', now());
  insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                           rider_id, commission_pct, status_code, fulfilment, delivery_mode)
  values (p_part, p_order, 'fc259100-0000-4000-8000-000000000001',
          'fc259200-0000-4000-8000-000000000001', 'delivery_platform', 8000,
          'fc259000-0000-4000-8000-000000000003', 20, 'on_the_way', 'delivery', 'platform_riders');
  insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total)
  values (p_part, 'fc259300-0000-4000-8000-000000000001', '{"en": "Platter"}', 1, 8000, 8000);
end $f$;

-- G. an unreadable message cannot settle an order without an amount
select t_order_259('fc259400-0000-4000-8000-000000000001',
                   'fc259500-0000-4000-8000-000000000001', 'cash');
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parse_status)
values
  ('fc259600-0000-4000-8000-000000000001', 't259', 'u1', 'incoming', '01027446123',
   'something the parser could not read', now(), now(), 'partial');
select t_as_authenticated('fc259000-0000-4000-8000-000000000001');
select t_assert(
  t_fails_259($q$select admin_attach_wallet_message(
    'fc259600-0000-4000-8000-000000000001', 'fc259400-0000-4000-8000-000000000001')$q$, '22023'),
  'attaching a message with no amount is refused: the admin has to say what it was for');
select t_assert(
  (admin_attach_wallet_message('fc259600-0000-4000-8000-000000000001',
                               'fc259400-0000-4000-8000-000000000001', 10500) ->> 'ok')::boolean,
  'and with the amount said it goes through');
select t_assert(
  (select amount_piasters from wallet_payment_claims
    where order_id = 'fc259400-0000-4000-8000-000000000001') = 10500,
  'the claim records the amount the admin gave');

-- H. a refusal on a cash order still charges the customer
reset role;
select set_config('request.jwt.claims', '', true);
select t_order_259('fc259400-0000-4000-8000-000000000002',
                   'fc259500-0000-4000-8000-000000000002', 'cash');
select t_as_authenticated('fc259000-0000-4000-8000-000000000003');
select order_part_outcome('fc259500-0000-4000-8000-000000000002', 'refused', 'wrong_item');
reset role;
select t_assert(
  (select coalesce(sum(amount), 0) from ledger_entries
    where order_id = 'fc259400-0000-4000-8000-000000000002'
      and account_type = 'customer' and entry_type = 'refusal_food_due') = 8000,
  'on a cash order the customer owes the food they refused');
select t_assert(
  (select coalesce(sum(amount), 0) from ledger_entries
    where order_id = 'fc259400-0000-4000-8000-000000000002'
      and account_type = 'customer' and entry_type = 'refusal_fee') = 2500,
  'and the fee for the trip');

-- and on a prepaid order it does not charge them a second time
select t_order_259('fc259400-0000-4000-8000-000000000003',
                   'fc259500-0000-4000-8000-000000000003', 'wallet');
select t_as_authenticated('fc259000-0000-4000-8000-000000000003');
select order_part_outcome('fc259500-0000-4000-8000-000000000003', 'refused', 'wrong_item');
reset role;
select t_assert(
  coalesce((select sum(amount) from ledger_entries
             where order_id = 'fc259400-0000-4000-8000-000000000003'
               and account_type = 'customer' and entry_type = 'refusal_food_due'), 0) <= 0,
  'a prepaid order is never charged the food again: at most it is given back');
select t_assert(
  coalesce((select sum(amount) from ledger_entries
             where order_id = 'fc259400-0000-4000-8000-000000000003'
               and account_type = 'customer' and entry_type = 'refusal_fee'), 0) <= 0,
  'and not the delivery fee again either');
select t_assert(
  (select coalesce(sum(amount), 0) from ledger_entries
    where order_id = 'fc259400-0000-4000-8000-000000000003'
      and account_type = 'vendor' and entry_type = 'refusal_food_due') = 8000,
  'the vendor is still paid for the food out of the money Ali already holds');

-- and when the platform bears the refused food, the customer gets it back
select t_order_259('fc259400-0000-4000-8000-000000000004',
                   'fc259500-0000-4000-8000-000000000004', 'wallet');
-- the writer itself, called with the payer rules the admin screen would choose
select record_refusal_ledger('fc259500-0000-4000-8000-000000000004', null, 'platform', 'platform');
select t_assert(
  (select coalesce(sum(amount), 0) from ledger_entries
    where order_id = 'fc259400-0000-4000-8000-000000000004'
      and account_type = 'customer' and entry_type = 'refusal_food_due') = -8000,
  'money the customer paid and somebody else bore is recorded as owed back to them');

-- and the same rule on the pool card a rider sees before he claims the bag
reset role;
select set_config('request.jwt.claims', '', true);
update order_parts set rider_id = null where id = 'fc259500-0000-4000-8000-000000000003';
-- the card is read through rider_pool(), which is the granted call; the card
-- itself is internal, so this asserts it as the owner
select set_config('request.jwt.claim.sub', '', true);
select t_assert(
  not (rider_pool_card_json('fc259400-0000-4000-8000-000000000003') ->> 'collects_at_door')::boolean,
  'the offers list says the order collects nothing at the door');
select t_assert(
  (rider_pool_card_json('fc259400-0000-4000-8000-000000000003') ->> 'cash_piasters')::bigint = 0,
  'and carries no cash figure for it');

-- I. a message whose answer was lost is decided by the sweep
reset role;
select set_config('request.jwt.claims', '', true);
select t_order_259('fc259400-0000-4000-8000-000000000005',
                   'fc259500-0000-4000-8000-000000000005', 'wallet');
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at) values
  ('fc259400-0000-4000-8000-000000000005', '027097075901', 10500, 'declared', now() + interval '10 minutes');
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc259600-0000-4000-8000-000000000002', 't259', 'l1', 'incoming', '01027446123', 'l1',
   now(), now(), 10500, '01010075902', '027097075901', 'parsed', 'arabic');
select t_assert(
  (select status from inbound_wallet_messages
    where id = 'fc259600-0000-4000-8000-000000000002') = 'unmatched',
  'the message is stored and, because the webhook answer was lost, never decided');
-- how many claims are already past their deadline is not this file's to know:
-- earlier files leave declared claims behind, and the suite is one transaction.
-- What this file proves is that the sweep expires those and not this one, which
-- has ten minutes left.
create temp table t259_stale on commit drop as
  select count(*) as n from wallet_payment_claims
   where status = 'declared' and expires_at <= now();
-- the assertion below runs as a signed-in admin, and the count is the owner's:
-- 106 hands a temp table to authenticated the same way
grant select on t259_stale to authenticated;
select t_as_authenticated('fc259000-0000-4000-8000-000000000001');
select t_assert((sweep_wallet_payments() ->> 'expired')::int = (select n from t259_stale),
  'the sweep expires the claims already past their deadline, and not this one');
reset role;
select set_config('request.jwt.claims', '', true);
select set_config('request.jwt.claim.sub', '', true);
select t_assert(
  (select status from inbound_wallet_messages
    where id = 'fc259600-0000-4000-8000-000000000002') = 'matched',
  'and the sweep decides it, so the order is paid without the customer polling');
select t_assert(
  (select status from wallet_payment_claims
    where order_id = 'fc259400-0000-4000-8000-000000000005') = 'confirmed',
  'the claim it was waiting for is confirmed');
-- the switch goes back off: the project ships it off, and a later file asserts
-- that, so a file that turns it on is the one that puts it back
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
rollback;
