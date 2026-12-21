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
-- 0282 credits the customer's balance the moment a refund is owed on an order he
-- paid for, and stamps refunded_at with how it went back. That is Ali's model: a
-- refund on a paid order returns to his balance without an admin, and an admin
-- only hands money back by hand when the balance cannot take it - a card, or a
-- transfer with nobody behind it. So the row is owed AND already returned, and
-- the assertions say both.
select t_assert(
  (select (x.value ->> 'refundOwedAt') is not null
      and (x.value ->> 'refundedAt') is not null
      and (x.value ->> 'refundNote') = 'credited to the customer balance'
      and (x.value ->> 'refundClaimId') = (select id::text from wallet_payment_claims
                                            where order_id = 'fc276300-0000-4000-8000-000000000001')
     from jsonb_array_elements(admin_wallet_inbound(null, 300) -> 'rows') x
    where (x.value ->> 'id') = 'fc276500-0000-4000-8000-000000000001'),
  'the row carries when it became owed, the claim, when it went back and how');
reset role;
select set_config('request.jwt.claims', '', true);
select t_assert(
  (select coalesce(sum(e.amount_piasters), 0) from customer_balance_entries e
     join wallet_payment_claims c on c.id = e.source_id
    where c.order_id = 'fc276300-0000-4000-8000-000000000001'
      and e.reason = 'refund_order' and e.source_kind = 'claim')
  = (select amount_piasters from wallet_payment_claims
      where order_id = 'fc276300-0000-4000-8000-000000000001'),
  'and the money really is in his balance, for the amount the claim says arrived');

-- 2. an auto-credited refund cannot be paid a second time by hand. This is the
--    property that stops a double payout: the admin call answers already and
--    changes nothing, and the balance does not move.
-- the balance is service_role's to read, so it is read here as the database
-- itself and the admin call is made as the admin, which is how it arrives.
create temp table t276_bal_before on commit drop as
  select customer_balance_piasters((select customer_id from orders
                                     where id = 'fc276300-0000-4000-8000-000000000001')) as bal;
select t_as_authenticated('fc276000-0000-4000-8000-000000000001');
select t_assert(
  (admin_wallet_refund_done((select id from wallet_payment_claims
                              where order_id = 'fc276300-0000-4000-8000-000000000001')) ->> 'already')::boolean,
  'the admin call on a refund the balance already took answers already');
reset role;
select set_config('request.jwt.claims', '', true);
select t_assert(
  customer_balance_piasters((select customer_id from orders
                              where id = 'fc276300-0000-4000-8000-000000000001'))
  = (select bal from t276_bal_before),
  'and it credits nothing: the customer is not paid twice for the same refusal');
select t_as_authenticated('fc276000-0000-4000-8000-000000000001');
select t_assert(
  (select (x.value ->> 'refundedAt') is not null
      and (x.value ->> 'outcome') = 'refund'
     from jsonb_array_elements(admin_wallet_inbound('refund', 300) -> 'rows') x
    where (x.value ->> 'id') = 'fc276500-0000-4000-8000-000000000001'),
  'and the row still says when it went back, under the same outcome');

-- 3. the late transfer: money that never had an order, and nobody behind it. It
--    names no claim, so its refund lives on the message and the message call
--    clears it. It has to be older than the wait an order gets: money that is
--    merely early is not a refund yet, because the customer may still declare
--    it for a live order.
reset role;
select set_config('request.jwt.claims', '', true);
update orders set cancelled_at = now(), cancel_reason = 'wallet payment did not arrive in time'
 where id = 'fc276300-0000-4000-8000-000000000002';
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc276500-0000-4000-8000-000000000002', 't276', 'p2', 'incoming', '01027446123', 'p2',
   now() - interval '1 hour', now() - interval '1 hour', 700, '01010075702', '027097076702',
   'parsed', 'arabic');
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
