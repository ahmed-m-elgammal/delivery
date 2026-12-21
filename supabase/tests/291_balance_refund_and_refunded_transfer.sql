-- 0288/0290: the balance refunds what was borne, and a refunded transfer is spent.
-- Rolls back. Ids use fc288.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values
  ('fc288000-0000-4000-8000-000000000001'),
  ('fc288000-0000-4000-8000-000000000002'),
  ('fc288000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc288000-0000-4000-8000-000000000001', 'google', true, 'T288 Customer', '01000028801'),
  ('fc288000-0000-4000-8000-000000000002', 'google', true, 'T288 Rider', '01000028802'),
  ('fc288000-0000-4000-8000-000000000003', 'google', true, 'T288 Admin', '01000028803');
insert into user_roles (user_id, role, status) values
  ('fc288000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fc288000-0000-4000-8000-000000000003', 'admin', 'approved');
insert into riders (user_id) values ('fc288000-0000-4000-8000-000000000002');
insert into vendors (id, type_code, slug, name, status) values
  ('fc288100-0000-4000-8000-000000000001', 'restaurant', 't288-a', '{"en": "A"}', 'active'),
  ('fc288100-0000-4000-8000-000000000002', 'restaurant', 't288-b', '{"en": "B"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, prep_time_min, phones) values
  ('fc288200-0000-4000-8000-000000000001', 'fc288100-0000-4000-8000-000000000001',
   'A', 'Street', 20, array['01111111111']),
  ('fc288200-0000-4000-8000-000000000002', 'fc288100-0000-4000-8000-000000000002',
   'B', 'Street', 20, array['01111111112']);

create or replace function t_fails_288(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_288(text, text) to authenticated;
-- 300 EGP in the balance, and a two-vendor order of 200 paid from it
insert into customer_balance_entries (user_id, amount_piasters, reason, source_kind)
values ('fc288000-0000-4000-8000-000000000001', 30000, 'admin_credit', null);
insert into orders (id, customer_id, payment_method, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone, placed_at)
values ('fc288300-0000-4000-8000-000000000001', 'fc288000-0000-4000-8000-000000000001',
        'balance', 20000, 0, 20000, 'Street 1', '01000028801', now());
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, status_code,
                         fulfilment, delivery_mode, items_total, commission_pct) values
  ('fc288400-0000-4000-8000-000000000001', 'fc288300-0000-4000-8000-000000000001',
   'fc288100-0000-4000-8000-000000000001', 'fc288200-0000-4000-8000-000000000001',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders', 10000, 20),
  ('fc288400-0000-4000-8000-000000000002', 'fc288300-0000-4000-8000-000000000001',
   'fc288100-0000-4000-8000-000000000002', 'fc288200-0000-4000-8000-000000000002',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders', 10000, 20);
insert into customer_balance_entries
  (user_id, amount_piasters, reason, source_kind, source_id, order_id, note)
values ('fc288000-0000-4000-8000-000000000001', -20000, 'order_payment', 'order',
        'fc288300-0000-4000-8000-000000000001', 'fc288300-0000-4000-8000-000000000001', 'paid');
select t_assert(customer_balance_piasters('fc288000-0000-4000-8000-000000000001') = 10000,
  'the balance paid the whole order: 300 taken to 100');
-- 1. one shop rejects its part: the customer gets that part back, not the order
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc288300-0000-4000-8000-000000000001', 'fc288400-0000-4000-8000-000000000001',
   'rejected', 'vendor_staff');
select t_assert(customer_balance_piasters('fc288000-0000-4000-8000-000000000001') = 20000,
  'one rejected part of a two-part order refunds that part, not the whole 200');
select t_assert(
  (select coalesce(sum(amount_piasters), 0) from customer_balance_entries
    where order_id = 'fc288300-0000-4000-8000-000000000001' and reason = 'refund_order') = 10000,
  'and the refund is the part the customer bore');
-- 2. then the rest of the order dies: the customer is back where he started
update orders set cancelled_at = now(), cancel_reason = 'test'
 where id = 'fc288300-0000-4000-8000-000000000001';
select t_assert(customer_balance_piasters('fc288000-0000-4000-8000-000000000001') = 30000,
  'a cancelled balance order gives back exactly what the balance took, no more');
select t_assert(
  (select coalesce(sum(amount_piasters), 0) from customer_balance_entries
    where order_id = 'fc288300-0000-4000-8000-000000000001' and reason = 'refund_order') = 20000,
  'and the credits add up to the payment, once');
-- 3. and nothing credits twice or negative when it happens again
select t_assert(not balance_order_refunds_itself('fc288300-0000-4000-8000-000000000001'),
  'a second refund call on a fully refunded order credits nothing');
select t_assert(customer_balance_piasters('fc288000-0000-4000-8000-000000000001') = 30000,
  'so the balance is unchanged');
-- 4. the balance cannot pay an order that is already moving
insert into orders (id, customer_id, payment_method, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone, placed_at)
values ('fc288300-0000-4000-8000-000000000002', 'fc288000-0000-4000-8000-000000000001',
        'cash', 5000, 0, 5000, 'Street 1', '01000028801', now());
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, status_code,
                         fulfilment, delivery_mode, rider_id, items_total, commission_pct) values
  ('fc288400-0000-4000-8000-000000000003', 'fc288300-0000-4000-8000-000000000002',
   'fc288100-0000-4000-8000-000000000001', 'fc288200-0000-4000-8000-000000000001',
   'delivery_platform', 'on_the_way', 'delivery', 'platform_riders',
   'fc288000-0000-4000-8000-000000000002', 5000, 20);
select t_as_authenticated('fc288000-0000-4000-8000-000000000001');
select t_assert(
  t_fails_288($q$select pay_order_from_balance('fc288300-0000-4000-8000-000000000002')$q$, '22023'),
  'an order a rider is already carrying cannot be paid from the balance');
reset role;
select set_config('request.jwt.claims', '', true);
select t_assert((select payment_method from orders where id = 'fc288300-0000-4000-8000-000000000002') = 'cash',
  'and its method did not flip under the rider');
-- 4b. the refund reads the split recorded when the customer paid, not today's
insert into orders (id, customer_id, payment_method, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone, placed_at)
values ('fc288300-0000-4000-8000-000000000004', 'fc288000-0000-4000-8000-000000000001',
        'cash', 100000, 0, 100000, 'Street 1', '01000028801', now());
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, status_code,
                         fulfilment, delivery_mode, items_total, commission_pct) values
  ('fc288400-0000-4000-8000-000000000004', 'fc288300-0000-4000-8000-000000000004',
   'fc288100-0000-4000-8000-000000000001', 'fc288200-0000-4000-8000-000000000001',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders', 100000, 20);
insert into customer_balance_entries (user_id, amount_piasters, reason, source_kind)
values ('fc288000-0000-4000-8000-000000000001', 100000, 'admin_credit', null);
select t_as_authenticated('fc288000-0000-4000-8000-000000000001');
select pay_order_from_balance('fc288300-0000-4000-8000-000000000004');
reset role;
select set_config('request.jwt.claims', '', true);
select t_assert(
  (select split ->> 'fee' from customer_balance_entries
    where order_id = 'fc288300-0000-4000-8000-000000000004' and reason = 'order_payment')::bigint = 0,
  'the payment records a split, and with no fee it is all in the part');
select t_assert(
  (select sum((x.value)::bigint) from customer_balance_entries e, jsonb_each(e.split) x
    where e.order_id = 'fc288300-0000-4000-8000-000000000004' and e.reason = 'order_payment')
  = (select -amount_piasters from customer_balance_entries
      where order_id = 'fc288300-0000-4000-8000-000000000004' and reason = 'order_payment'),
  'and the shares add up to exactly what the balance took');

update order_parts set items_total = 60000
 where id = 'fc288400-0000-4000-8000-000000000004';
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc288300-0000-4000-8000-000000000004', 'fc288400-0000-4000-8000-000000000004',
   'rejected', 'vendor_staff');
select t_assert(
  (select coalesce(sum(amount_piasters), 0) from customer_balance_entries
    where order_id = 'fc288300-0000-4000-8000-000000000004' and reason = 'refund_order') = 100000,
  'a part re-priced after payment still refunds the share the customer paid');

insert into orders (id, customer_id, payment_method, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone, placed_at)
values ('fc288300-0000-4000-8000-000000000005', 'fc288000-0000-4000-8000-000000000001',
        'balance', 8000, 0, 8000, 'Street 1', '01000028801', now());
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, status_code,
                         fulfilment, delivery_mode, items_total, commission_pct) values
  ('fc288400-0000-4000-8000-000000000005', 'fc288300-0000-4000-8000-000000000005',
   'fc288100-0000-4000-8000-000000000001', 'fc288200-0000-4000-8000-000000000001',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders', 8000, 20);
insert into customer_balance_entries
  (user_id, amount_piasters, reason, source_kind, source_id, order_id, note)
values ('fc288000-0000-4000-8000-000000000001', -8000, 'order_payment', 'order',
        'fc288300-0000-4000-8000-000000000005', 'fc288300-0000-4000-8000-000000000005', 'old row');
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc288300-0000-4000-8000-000000000005', 'fc288400-0000-4000-8000-000000000005',
   'rejected', 'vendor_staff');
select t_assert(
  (select coalesce(sum(amount_piasters), 0) from customer_balance_entries
    where order_id = 'fc288300-0000-4000-8000-000000000005' and reason = 'refund_order') = 8000,
  'an order with no recorded split still refunds, by today''s arithmetic');
-- 4c. a one-part order rejected outright: the food AND the fee come back, even
insert into orders (id, customer_id, payment_method, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone, placed_at)
values ('fc288300-0000-4000-8000-000000000006', 'fc288000-0000-4000-8000-000000000001',
        'cash', 100000, 10000, 110000, 'Street 1', '01000028801', now());
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, status_code,
                         fulfilment, delivery_mode, items_total, commission_pct) values
  ('fc288400-0000-4000-8000-000000000006', 'fc288300-0000-4000-8000-000000000006',
   'fc288100-0000-4000-8000-000000000001', 'fc288200-0000-4000-8000-000000000001',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders', 100000, 20);
insert into customer_balance_entries (user_id, amount_piasters, reason, source_kind)
values ('fc288000-0000-4000-8000-000000000001', 110000, 'admin_credit', null);
select t_as_authenticated('fc288000-0000-4000-8000-000000000001');
select pay_order_from_balance('fc288300-0000-4000-8000-000000000006');
reset role;
select set_config('request.jwt.claims', '', true);
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc288300-0000-4000-8000-000000000006', 'fc288400-0000-4000-8000-000000000006',
   'rejected', 'vendor_staff');
select t_assert(
  (select cancelled_at from orders where id = 'fc288300-0000-4000-8000-000000000006') is null,
  'a vendor rejection leaves the order uncancelled, which is why the fee was stranded');
select t_assert(
  (select coalesce(sum(amount_piasters), 0) from customer_balance_entries
    where order_id = 'fc288300-0000-4000-8000-000000000006' and reason = 'refund_order') = 110000,
  'a single-part rejection gives back the food and the delivery fee');
update orders set cancelled_at = now(), cancel_reason = 'test'
 where id = 'fc288300-0000-4000-8000-000000000006';
select t_assert(
  (select coalesce(sum(amount_piasters), 0) from customer_balance_entries
    where order_id = 'fc288300-0000-4000-8000-000000000006' and reason = 'refund_order') = 110000,
  'and a cancellation after it pays nothing twice');

insert into orders (id, customer_id, payment_method, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone, placed_at)
values ('fc288300-0000-4000-8000-000000000007', 'fc288000-0000-4000-8000-000000000001',
        'cash', 40000, 5000, 45000, 'Street 1', '01000028801', now());
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, status_code,
                         fulfilment, delivery_mode, items_total, commission_pct) values
  ('fc288400-0000-4000-8000-000000000007', 'fc288300-0000-4000-8000-000000000007',
   'fc288100-0000-4000-8000-000000000001', 'fc288200-0000-4000-8000-000000000001',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders', 20000, 20),
  ('fc288400-0000-4000-8000-000000000008', 'fc288300-0000-4000-8000-000000000007',
   'fc288100-0000-4000-8000-000000000002', 'fc288200-0000-4000-8000-000000000002',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders', 20000, 20);
insert into customer_balance_entries (user_id, amount_piasters, reason, source_kind)
values ('fc288000-0000-4000-8000-000000000001', 45000, 'admin_credit', null);
select t_as_authenticated('fc288000-0000-4000-8000-000000000001');
select pay_order_from_balance('fc288300-0000-4000-8000-000000000007');
reset role;
select set_config('request.jwt.claims', '', true);
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc288300-0000-4000-8000-000000000007', 'fc288400-0000-4000-8000-000000000007',
   'rejected', 'vendor_staff'),
  ('fc288300-0000-4000-8000-000000000007', 'fc288400-0000-4000-8000-000000000008',
   'rejected', 'vendor_staff');
select t_assert(
  (select coalesce(sum(amount_piasters), 0) from customer_balance_entries
    where order_id = 'fc288300-0000-4000-8000-000000000007' and reason = 'refund_order') = 45000,
  'two parts rejected one after the other give back the whole 45000, fee included');
-- 4d. the reviewer's sequence: a part dies before the customer pays, then the
insert into orders (id, customer_id, payment_method, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone, placed_at)
values ('fc288300-0000-4000-8000-000000000008', 'fc288000-0000-4000-8000-000000000001',
        'cash', 180000, 20000, 200000, 'Street 1', '01000028801', now());
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, status_code,
                         fulfilment, delivery_mode, items_total, commission_pct) values
  ('fc288400-0000-4000-8000-000000000009', 'fc288300-0000-4000-8000-000000000008',
   'fc288100-0000-4000-8000-000000000001', 'fc288200-0000-4000-8000-000000000001',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders', 90000, 20),
  ('fc288400-0000-4000-8000-00000000000a', 'fc288300-0000-4000-8000-000000000008',
   'fc288100-0000-4000-8000-000000000002', 'fc288200-0000-4000-8000-000000000002',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders', 90000, 20);
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc288300-0000-4000-8000-000000000008', 'fc288400-0000-4000-8000-000000000009',
   'rejected', 'vendor_staff');
select t_assert(
  not exists (select 1 from customer_balance_entries
               where order_id = 'fc288300-0000-4000-8000-000000000008' and reason = 'refund_order'),
  'nothing is refunded before the customer has paid anything');
insert into customer_balance_entries (user_id, amount_piasters, reason, source_kind)
values ('fc288000-0000-4000-8000-000000000001', 200000, 'admin_credit', null);
select t_as_authenticated('fc288000-0000-4000-8000-000000000001');
select pay_order_from_balance('fc288300-0000-4000-8000-000000000008');
reset role;
select set_config('request.jwt.claims', '', true);
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc288300-0000-4000-8000-000000000008', 'fc288400-0000-4000-8000-00000000000a',
   'rejected', 'vendor_staff');
select t_assert(
  (select coalesce(sum(amount_piasters), 0) from customer_balance_entries
    where order_id = 'fc288300-0000-4000-8000-000000000008' and reason = 'refund_order') = 110000,
  'the last live part gives back its share and the fee');
update orders set cancelled_at = now(), cancel_reason = 'test'
 where id = 'fc288300-0000-4000-8000-000000000008';
select t_assert(
  (select coalesce(sum(amount_piasters), 0) from customer_balance_entries
    where order_id = 'fc288300-0000-4000-8000-000000000008' and reason = 'refund_order') = 200000,
  'and the cancellation gives back the part that died before payment: exactly what was taken');
select t_assert(
  (select count(*) from customer_balance_entries
    where order_id = 'fc288300-0000-4000-8000-000000000008' and reason = 'refund_order') = 3,
  'one row per cause: two parts and the fee');
-- 4e. a cancellation does not refund a part that already delivered
insert into orders (id, customer_id, payment_method, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone, placed_at)
values ('fc288300-0000-4000-8000-000000000009', 'fc288000-0000-4000-8000-000000000001',
        'cash', 60000, 10000, 70000, 'Street 1', '01000028801', now());
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, status_code,
                         fulfilment, delivery_mode, rider_id, items_total, commission_pct) values
  ('fc288400-0000-4000-8000-00000000000b', 'fc288300-0000-4000-8000-000000000009',
   'fc288100-0000-4000-8000-000000000001', 'fc288200-0000-4000-8000-000000000001',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders',
   'fc288000-0000-4000-8000-000000000002', 30000, 20),
  ('fc288400-0000-4000-8000-00000000000c', 'fc288300-0000-4000-8000-000000000009',
   'fc288100-0000-4000-8000-000000000002', 'fc288200-0000-4000-8000-000000000002',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders', null, 30000, 20);
insert into customer_balance_entries (user_id, amount_piasters, reason, source_kind)
values ('fc288000-0000-4000-8000-000000000001', 70000, 'admin_credit', null);
select t_as_authenticated('fc288000-0000-4000-8000-000000000001');
select pay_order_from_balance('fc288300-0000-4000-8000-000000000009');
reset role;
select set_config('request.jwt.claims', '', true);
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc288300-0000-4000-8000-000000000009', 'fc288400-0000-4000-8000-00000000000b',
   'delivered', 'rider');
select t_assert(
  (select status_code from order_parts where id = 'fc288400-0000-4000-8000-00000000000b') = 'delivered',
  'one part is delivered and the other was never accepted');
update orders set cancelled_at = now(), cancel_reason = 'test'
 where id = 'fc288300-0000-4000-8000-000000000009';
select t_assert(
  (select coalesce(sum(amount_piasters), 0) from customer_balance_entries
    where order_id = 'fc288300-0000-4000-8000-000000000009' and reason = 'refund_order') = 30000,
  'only the undelivered part comes back: the delivered share stays, and Ali pays that vendor once');
select t_assert(
  not exists (select 1 from customer_balance_entries
               where order_id = 'fc288300-0000-4000-8000-000000000009'
                 and reason = 'refund_order'
                 and source_id = 'fc288400-0000-4000-8000-00000000000b'),
  'the delivered part has no refund row of its own');
-- 5. a transfer whose money went back cannot pay an order
insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc288300-0000-4000-8000-000000000003', 'fc288000-0000-4000-8000-000000000001', 'cash', 700, now());
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   refund_owed_at, refunded_at)
values
  ('fc288500-0000-4000-8000-000000000001', 't288', 'r1', 'incoming', '01025846123', 'r1',
   now(), now(), 700, '01010028801', '027097078801', 'parsed', 'arabic',
   now() - interval '1 hour', now() - interval '50 minutes');
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at)
values ('fc288300-0000-4000-8000-000000000003', '027097078801', 700, 'declared',
        now() + interval '10 minutes');
select t_assert(
  (match_wallet_message('fc288500-0000-4000-8000-000000000001') ->> 'why') = 'refunded',
  'the matcher refuses a transfer that was already paid back');
select t_assert(
  (select status from inbound_wallet_messages where id = 'fc288500-0000-4000-8000-000000000001') = 'unmatched',
  'and the message stays where it is, not matched');

insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   refund_owed_at, refunded_at)
values
  ('fc288500-0000-4000-8000-000000000002', 't288', 'r2', 'incoming', '01025846123', 'r2',
   now(), now(), 700, '01010028802', '027097078802', 'parsed', 'arabic',
   now() - interval '1 hour', now() - interval '50 minutes');
select t_as_authenticated('fc288000-0000-4000-8000-000000000003');
select t_assert(
  t_fails_288($q$select admin_attach_wallet_message(
    'fc288500-0000-4000-8000-000000000002', 'fc288300-0000-4000-8000-000000000003', 700)$q$, '22023'),
  'and an admin cannot attach one by hand either');

reset role;
select set_config('request.jwt.claims', '', true);
select t_as_authenticated('fc288000-0000-4000-8000-000000000001');
select t_assert(
  (submit_wallet_payment('fc288300-0000-4000-8000-000000000003', '027097078801', 700)
     ->> 'status') = 'used',
  'and the checkout tells the customer the code is spent rather than showing an error');
-- the switch goes back off: the project ships it off, and a later file asserts
-- that, so a file that turns it on is the one that puts it back
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
rollback;
