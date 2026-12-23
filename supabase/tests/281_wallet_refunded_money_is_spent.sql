-- 0281: the two admin calls refuse money that was already sent back. Rolls back.
--
-- 0262 records refunded_at when Ali hands a transfer back, and nothing read it:
-- an admin could attach that transfer to an order and settle it, or restore a
-- dismissed row that had been refunded and put it back in the queue. The money
-- is in the customer's hand and the order would be paid with it.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values
  ('fc281000-0000-4000-8000-000000000001'),
  ('fc281000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc281000-0000-4000-8000-000000000001', 'google', true, 'T281 Admin', '01000028101'),
  ('fc281000-0000-4000-8000-000000000002', 'google', true, 'T281 Customer', '01000028102');
insert into user_roles (user_id, role, status) values
  ('fc281000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fc281100-0000-4000-8000-000000000001', 'restaurant', 't281-shop',
   '{"ar": "مطبخ", "en": "T281 Kitchen"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, prep_time_min, phones) values
  ('fc281200-0000-4000-8000-000000000001', 'fc281100-0000-4000-8000-000000000001',
   'Arish', 'El Arish', 20, array['01111111111']);
insert into items (id, vendor_id, name) values
  ('fc281300-0000-4000-8000-000000000001', 'fc281100-0000-4000-8000-000000000001',
   '{"ar": "طبق", "en": "Dish"}');

create or replace function t_order_281(p_order uuid, p_part uuid, p_total bigint)
returns void language plpgsql as $f$
begin
  insert into orders (id, settings_snapshot, customer_id, payment_method, items_total,
                      delivery_fee_total, total_payable, address_line, address_phone, placed_at)
  values (p_order, '{"commission_pct":20}', 'fc281000-0000-4000-8000-000000000002', 'cash',
          p_total, 0, p_total, 'Street 1', '01000028102', now());
  insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                           commission_pct, status_code, fulfilment, delivery_mode)
  values (p_part, p_order, 'fc281100-0000-4000-8000-000000000001',
          'fc281200-0000-4000-8000-000000000001', 'delivery_platform', p_total,
          20, 'placed', 'delivery', 'platform_riders');
  insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total)
  values (p_part, 'fc281300-0000-4000-8000-000000000001', '{"en": "Dish"}', 1, p_total, p_total);
end $f$;

create or replace function t_fails_281(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_281(text, text) to authenticated;

select t_order_281('fc281400-0000-4000-8000-000000000001',
                   'fc281500-0000-4000-8000-000000000001', 500);
select t_order_281('fc281400-0000-4000-8000-000000000002',
                   'fc281500-0000-4000-8000-000000000002', 600);

-- a transfer Ali already handed back, and a transfer he has not
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   refund_owed_at, refunded_at)
values
  ('fc281600-0000-4000-8000-000000000001', 't281', 'r1', 'incoming', '01027446123', 'r1',
   now(), now(), 500, '01010028101', '027097081001', 'parsed', 'arabic',
   now() - interval '1 day', now() - interval '1 hour');
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc281600-0000-4000-8000-000000000002', 't281', 'r2', 'incoming', '01027446123', 'r2',
   now(), now(), 600, '01010028102', '027097081002', 'parsed', 'arabic');

select t_as_authenticated('fc281000-0000-4000-8000-000000000001');
select t_assert(
  t_fails_281($q$select admin_attach_wallet_message(
    'fc281600-0000-4000-8000-000000000001', 'fc281400-0000-4000-8000-000000000001')$q$, '22023'),
  'attaching a transfer that was already sent back is refused');
select t_assert(
  (select status from inbound_wallet_messages
    where id = 'fc281600-0000-4000-8000-000000000001') = 'unmatched',
  'and the row is left as it was');
select t_assert(
  not exists (select 1 from wallet_payment_claims
               where order_id = 'fc281400-0000-4000-8000-000000000001'),
  'so the order it would have settled is still unpaid');

select t_assert(
  (admin_attach_wallet_message('fc281600-0000-4000-8000-000000000002',
                               'fc281400-0000-4000-8000-000000000002') ->> 'ok')::boolean,
  'a transfer that was not refunded still attaches, so the guard refuses only what it is meant to');
select t_assert(
  (select status from wallet_payment_claims
    where order_id = 'fc281400-0000-4000-8000-000000000002') = 'confirmed',
  'and settles the order');

-- a dismissed row that was also refunded: restoring it would put money the
-- customer has back into the queue as if it were available
reset role;
select set_config('request.jwt.claims', '', true);
select t_as_authenticated('fc281000-0000-4000-8000-000000000001');
select t_assert(
  (admin_dismiss_wallet_message('fc281600-0000-4000-8000-000000000001',
                                'sent back to the customer') ->> 'ok')::boolean,
  'the row can be dismissed');
select t_assert(
  t_fails_281($q$select admin_restore_wallet_message('fc281600-0000-4000-8000-000000000001')$q$,
              '22023'),
  'but it cannot be restored: the money is already back with the customer');
reset role;
select set_config('request.jwt.claims', '', true);
select t_assert(
  (select status from inbound_wallet_messages
    where id = 'fc281600-0000-4000-8000-000000000001') = 'dismissed',
  'and it stays dismissed, out of the queue');

update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
rollback;
