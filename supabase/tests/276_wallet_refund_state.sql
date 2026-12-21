-- 0276: the ledger row says whether a refund is still owed or was handed back.
--
-- Two kinds of money can be owed back and they live on two records (0260, 0262),
-- so the row has to carry both: when it became owed, when it was handed back, and
-- which record the admin call has to be made against. And a payment whose order
-- was refused - the commonest way an order ends - was reading as 'matched' while
-- the money was owed and the row offered nothing to clear it. Rolls back.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values
  ('fc276000-0000-4000-8000-000000000001'),
  ('fc276000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc276000-0000-4000-8000-000000000001', 'google', true, 'T276 Admin', '01000027601'),
  ('fc276000-0000-4000-8000-000000000002', 'google', true, 'T276 Customer', '01000027602');
insert into user_roles (user_id, role, status) values
  ('fc276000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fc276100-0000-4000-8000-000000000001', 'restaurant', 't276-shop',
   '{"ar": "مطبخ", "en": "T276 Kitchen"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, prep_time_min, phones) values
  ('fc276200-0000-4000-8000-000000000001', 'fc276100-0000-4000-8000-000000000001',
   'Arish', 'El Arish', 20, array['01111111111']);

-- o1: paid by wallet, then the vendor refuses it. o2: cancelled before its money
-- arrived, so the transfer that lands afterwards belongs to no live order.
insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc276300-0000-4000-8000-000000000001', 'fc276000-0000-4000-8000-000000000002', 'wallet', 500, now()),
  ('fc276300-0000-4000-8000-000000000002', 'fc276000-0000-4000-8000-000000000002', 'wallet', 700, now());
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, status_code, fulfilment, delivery_mode) values
  ('fc276400-0000-4000-8000-000000000001', 'fc276300-0000-4000-8000-000000000001',
   'fc276100-0000-4000-8000-000000000001', 'fc276200-0000-4000-8000-000000000001',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders'),
  ('fc276400-0000-4000-8000-000000000002', 'fc276300-0000-4000-8000-000000000002',
   'fc276100-0000-4000-8000-000000000001', 'fc276200-0000-4000-8000-000000000001',
   'delivery_platform', 'placed', 'delivery', 'platform_riders');

insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   status, matched_order_id, match_kind)
values
  ('fc276500-0000-4000-8000-000000000001', 't276', 'p1', 'incoming', '01027446123', 'p1',
   now(), now(), 500, '01010075701', '027097076701', 'parsed', 'arabic',
   'matched', 'fc276300-0000-4000-8000-000000000001', 'reference');
insert into wallet_payment_claims
  (order_id, declared_reference, amount_piasters, status, expires_at, confirmed_at,
   inbound_message_id, match_kind)
values
  ('fc276300-0000-4000-8000-000000000001', '027097076701', 500, 'confirmed',
   now() + interval '10 minutes', now(), 'fc276500-0000-4000-8000-000000000001', 'reference');

-- before the refusal: the row is a payment, and nothing is owed
select t_as_authenticated('fc276000-0000-4000-8000-000000000001');
select t_assert(
  (select x.value ->> 'outcome' from jsonb_array_elements(admin_wallet_inbound(null, 300) -> 'rows') x
    where (x.value ->> 'id') = 'fc276500-0000-4000-8000-000000000001') = 'matched'
  and (select (x.value ->> 'refundOwedAt') is null
         from jsonb_array_elements(admin_wallet_inbound(null, 300) -> 'rows') x
        where (x.value ->> 'id') = 'fc276500-0000-4000-8000-000000000001'),
  'a paid order that is still alive is a payment, and nothing is owed on it');

-- 1. the vendor refuses. The claim is owed a refund and the ledger has to say so:
--    a refusal never touches orders.cancelled_at, so before this the row read
--    'matched' while the money was owed back and no row could clear it.
reset role;
select set_config('request.jwt.claims', '', true);
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc276300-0000-4000-8000-000000000001', 'fc276400-0000-4000-8000-000000000001', 'rejected', 'vendor_staff');

select t_as_authenticated('fc276000-0000-4000-8000-000000000001');
select t_assert(
  (select x.value ->> 'outcome' from jsonb_array_elements(admin_wallet_inbound(null, 300) -> 'rows') x
    where (x.value ->> 'id') = 'fc276500-0000-4000-8000-000000000001') = 'refund',
  'a refused order leaves a refund owed, and the ledger says refund');
select t_assert(
  (select (x.value ->> 'refundOwedAt') is not null
      and (x.value ->> 'refundedAt') is null
      and (x.value ->> 'refundClaimId') = (select id::text from wallet_payment_claims
                                            where order_id = 'fc276300-0000-4000-8000-000000000001')
     from jsonb_array_elements(admin_wallet_inbound(null, 300) -> 'rows') x
    where (x.value ->> 'id') = 'fc276500-0000-4000-8000-000000000001'),
  'the row carries when it became owed and the claim that has to be cleared');

-- 2. the money goes back: the row says when, and stays a refund row
select t_assert(
  (admin_wallet_refund_done((select id from wallet_payment_claims
                              where order_id = 'fc276300-0000-4000-8000-000000000001')) ->> 'ok')::boolean,
  'the admin can say the claim refund was handed back');
select t_assert(
  (select (x.value ->> 'refundedAt') is not null
      and (x.value ->> 'outcome') = 'refund'
     from jsonb_array_elements(admin_wallet_inbound('refund', 300) -> 'rows') x
    where (x.value ->> 'id') = 'fc276500-0000-4000-8000-000000000001'),
  'and the same row now says when it was handed back, under the same outcome');

-- 3. the late transfer: money that never had an order. Its refund lives on the
--    message, so the row names no claim and the message call clears it.
reset role;
select set_config('request.jwt.claims', '', true);
update orders set cancelled_at = now(), cancel_reason = 'wallet payment did not arrive in time'
 where id = 'fc276300-0000-4000-8000-000000000002';
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc276500-0000-4000-8000-000000000002', 't276', 'p2', 'incoming', '01027446123', 'p2',
   now(), now(), 700, '01010075702', '027097076702', 'parsed', 'arabic');
select match_wallet_messages(array['fc276500-0000-4000-8000-000000000002'::uuid]);

select t_as_authenticated('fc276000-0000-4000-8000-000000000001');
select t_assert(
  (select (x.value ->> 'outcome') = 'refund'
      and (x.value ->> 'refundOwedAt') is not null
      and (x.value ->> 'refundClaimId') is null
     from jsonb_array_elements(admin_wallet_inbound(null, 300) -> 'rows') x
    where (x.value ->> 'id') = 'fc276500-0000-4000-8000-000000000002'),
  'money that never had an order is owed on the message itself, and the row says so');
select t_assert(
  (admin_wallet_message_refund_done('fc276500-0000-4000-8000-000000000002') ->> 'ok')::boolean,
  'the admin can hand that one back too');
select t_assert(
  (select (x.value ->> 'refundedAt') is not null
     from jsonb_array_elements(admin_wallet_inbound('refund', 300) -> 'rows') x
    where (x.value ->> 'id') = 'fc276500-0000-4000-8000-000000000002'),
  'and the row carries the date the server stamped on it');

-- the switch goes back off: the project ships it off, and a later file asserts
-- that, so a file that turns it on is the one that puts it back
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
rollback;
