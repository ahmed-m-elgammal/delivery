-- 0260/0262: money that arrived for no live order is a refund Ali can see and
-- clear. Rolls back.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values
  ('fc257000-0000-4000-8000-000000000001'),
  ('fc257000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc257000-0000-4000-8000-000000000001', 'google', true, 'T257 Admin', '01000027201'),
  ('fc257000-0000-4000-8000-000000000002', 'google', true, 'T257 Customer', '01000027202');
insert into user_roles (user_id, role, status) values
  ('fc257000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fc257100-0000-4000-8000-000000000001', 'restaurant', 't257-shop',
   '{"ar": "مطبخ", "en": "T257 Kitchen"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, prep_time_min, phones) values
  ('fc257200-0000-4000-8000-000000000001', 'fc257100-0000-4000-8000-000000000001',
   'Arish', 'El Arish', 20, array['01111111111']);

-- two orders that were paid by wallet: one the vendor then refused, one that was
-- cancelled before its money arrived
insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc257300-0000-4000-8000-000000000001', 'fc257000-0000-4000-8000-000000000002', 'wallet', 500, now()),
  ('fc257300-0000-4000-8000-000000000002', 'fc257000-0000-4000-8000-000000000002', 'wallet', 700, now());
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, status_code, fulfilment, delivery_mode) values
  ('fc257400-0000-4000-8000-000000000001', 'fc257300-0000-4000-8000-000000000001',
   'fc257100-0000-4000-8000-000000000001', 'fc257200-0000-4000-8000-000000000001',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders'),
  ('fc257400-0000-4000-8000-000000000002', 'fc257300-0000-4000-8000-000000000002',
   'fc257100-0000-4000-8000-000000000001', 'fc257200-0000-4000-8000-000000000001',
   'delivery_platform', 'placed', 'delivery', 'platform_riders');

insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc257500-0000-4000-8000-000000000001', 't257', 'p1', 'incoming', '01027446123', 'p1',
   now(), now(), 500, '01010075701', '027097075701', 'parsed', 'arabic');
insert into wallet_payment_claims
  (order_id, declared_reference, amount_piasters, status, expires_at, confirmed_at,
   inbound_message_id, match_kind)
values
  ('fc257300-0000-4000-8000-000000000001', '027097075701', 500, 'confirmed',
   now() + interval '10 minutes', now(), 'fc257500-0000-4000-8000-000000000001', 'reference');

-- 1. the vendor refuses after the customer paid. The claim was confirmed and
-- nothing touched orders.cancelled_at, so before 0260 the money was stranded.
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc257300-0000-4000-8000-000000000001', 'fc257400-0000-4000-8000-000000000001', 'rejected', 'vendor_staff');
select t_assert(
  (select refund_owed_at from wallet_payment_claims
    where order_id = 'fc257300-0000-4000-8000-000000000001') is not null,
  'a vendor refusal marks the paid claim as a refund owed');
select t_assert(
  (select status from wallet_payment_claims
    where order_id = 'fc257300-0000-4000-8000-000000000001') = 'confirmed',
  'and the claim stays confirmed: the money did arrive');

-- 2. the late payment: the wait ran out, the sweep cancelled the order, and only
-- then did the transfer's message land
update wallet_payment_claims
   set status = 'expired', expires_at = now() - interval '1 minute'
 where order_id = 'fc257300-0000-4000-8000-000000000002';
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at)
values ('fc257300-0000-4000-8000-000000000002', '027097075702', 700, 'declared', now() - interval '1 minute');
update orders set cancelled_at = now(), cancel_reason = 'wallet payment did not arrive in time'
 where id = 'fc257300-0000-4000-8000-000000000002';
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc257500-0000-4000-8000-000000000002', 't257', 'p2', 'incoming', '01027446123', 'p2',
   now(), now(), 700, '01010075702', '027097075702', 'parsed', 'arabic');
select t_assert(
  (match_wallet_messages(array['fc257500-0000-4000-8000-000000000002'::uuid])
     -> 'decisions' -> 0 ->> 'why') = 'no_candidate',
  'the late transfer matches no live order');
select t_assert(
  (select refund_owed_at from inbound_wallet_messages
    where id = 'fc257500-0000-4000-8000-000000000002') is not null,
  'so it is recorded as money owed back');
select t_assert(
  (select refund_order_id from inbound_wallet_messages
    where id = 'fc257500-0000-4000-8000-000000000002') = 'fc257300-0000-4000-8000-000000000002',
  'and it names the order it was meant for, which is what makes it traceable');

-- money that is merely early is not a refund: the customer may still declare it
insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc257300-0000-4000-8000-000000000003', 'fc257000-0000-4000-8000-000000000002', 'cash', 900, now());
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template)
values
  ('fc257500-0000-4000-8000-000000000003', 't257', 'p3', 'incoming', '01027446123', 'p3',
   now(), now(), 900, '01010075703', '027097075703', 'parsed', 'arabic');
select t_assert(
  (match_wallet_messages(array['fc257500-0000-4000-8000-000000000003'::uuid])
     -> 'decisions' -> 0 ->> 'why') = 'no_candidate',
  'a transfer that arrived before its order was declared matches nothing yet');
select t_assert(
  (select refund_owed_at from inbound_wallet_messages
    where id = 'fc257500-0000-4000-8000-000000000003') is null,
  'and it is not called a refund: the customer can still declare it');

-- and when it does find its order, the refund flag goes away
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at)
values ('fc257300-0000-4000-8000-000000000003', '027097075703', 900, 'declared',
        now() + interval '10 minutes');
select t_assert(
  (match_wallet_messages(array['fc257500-0000-4000-8000-000000000003'::uuid])
     -> 'decisions' -> 0 ->> 'result') = 'matched',
  'declaring the code pays the order');
select t_assert(
  (select refund_owed_at from inbound_wallet_messages
    where id = 'fc257500-0000-4000-8000-000000000003') is null,
  'and the message is a payment, not money owed back');

-- 3. the ledger says refund, not waiting
select t_as_authenticated('fc257000-0000-4000-8000-000000000001');
select t_assert(
  exists (select 1 from jsonb_array_elements(admin_wallet_inbound(null, 300, null) -> 'rows') x
           where (x.value ->> 'id') = 'fc257500-0000-4000-8000-000000000002'
             and (x.value ->> 'outcome') = 'refund'),
  'the ledger calls the late transfer a refund, not a payment nobody claimed');

-- 4. the list Ali clears: both kinds of money, and the done state
select t_assert(
  exists (select 1 from jsonb_array_elements(admin_wallet_refunds(300, false) -> 'rows') x
           where (x.value ->> 'orderId') = 'fc257300-0000-4000-8000-000000000001'
             and (x.value ->> 'source') = 'claim'),
  'the refused order is in the refund list as a claim');
select t_assert(
  exists (select 1 from jsonb_array_elements(admin_wallet_refunds(300, false) -> 'rows') x
           where (x.value ->> 'orderId') = 'fc257300-0000-4000-8000-000000000002'
             and (x.value ->> 'source') = 'message'),
  'and the late transfer is in it as a message, traced to its order');

create temp table t257_ids on commit drop as
  select (select id from wallet_payment_claims
           where order_id = 'fc257300-0000-4000-8000-000000000001') as claim_id,
         'fc257500-0000-4000-8000-000000000002'::uuid as message_id;

select t_assert(
  (admin_wallet_refund_done((select claim_id from t257_ids)) ->> 'ok')::boolean,
  'the admin can say a claim refund was handed back');
select t_assert(
  (admin_wallet_message_refund_done((select message_id from t257_ids)) ->> 'ok')::boolean,
  'and the same for money that never had a claim');
select t_assert(
  not exists (select 1 from jsonb_array_elements(admin_wallet_refunds(300) -> 'rows') x
               where (x.value ->> 'orderId') in ('fc257300-0000-4000-8000-000000000001',
                                                 'fc257300-0000-4000-8000-000000000002')),
  'both are gone from the list of what he still owes');
select t_assert(
  exists (select 1 from jsonb_array_elements(admin_wallet_refunds(300, false) -> 'rows') x
           where (x.value ->> 'orderId') = 'fc257300-0000-4000-8000-000000000002'
             and (x.value ->> 'refundedAt') is not null),
  'and both are still on the record when he asks for everything');
-- the switch goes back off: the project ships it off, and a later file asserts
-- that, so a file that turns it on is the one that puts it back
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
rollback;
