-- 0280/0282: the refund balance, and the two ways money reaches it.
-- Rolls back.
reset role;
begin;
select set_config('request.jwt.claims', '', true);

insert into auth.users (id) values
  ('fc287000-0000-4000-8000-000000000001'),
  ('fc28a000-0000-4000-8000-000000000002'),
  ('fc28a000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc287000-0000-4000-8000-000000000001', 'google', true, 'T280 Admin', '01000028001'),
  ('fc28a000-0000-4000-8000-000000000002', 'google', true, 'T280 Customer', '01000028002'),
  ('fc28a000-0000-4000-8000-000000000003', 'google', true, 'T280 Other', '01000028003');
insert into user_roles (user_id, role, status) values
  ('fc287000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fc287100-0000-4000-8000-000000000001', 'restaurant', 't280-shop',
   '{"ar": "مطبخ", "en": "T280 Kitchen"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fc287200-0000-4000-8000-000000000001', 'fc287100-0000-4000-8000-000000000001',
   'Arish', 'El Arish', array['01111111111']);

-- three orders for the same customer: one paid by wallet, one by card, one that
-- was cancelled before its transfer arrived
insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc287300-0000-4000-8000-000000000001', 'fc28a000-0000-4000-8000-000000000002', 'wallet', 500, now()),
  ('fc287300-0000-4000-8000-000000000002', 'fc28a000-0000-4000-8000-000000000002', 'wallet', 700, now()),
  ('fc287300-0000-4000-8000-000000000003', 'fc28a000-0000-4000-8000-000000000002', 'wallet', 900, now());
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, status_code, fulfilment, delivery_mode) values
  ('fc287400-0000-4000-8000-000000000001', 'fc287300-0000-4000-8000-000000000001',
   'fc287100-0000-4000-8000-000000000001', 'fc287200-0000-4000-8000-000000000001',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders'),
  ('fc287400-0000-4000-8000-000000000002', 'fc287300-0000-4000-8000-000000000002',
   'fc287100-0000-4000-8000-000000000001', 'fc287200-0000-4000-8000-000000000001',
   'delivery_platform', 'accepted', 'delivery', 'platform_riders'),
  ('fc287400-0000-4000-8000-000000000003', 'fc287300-0000-4000-8000-000000000003',
   'fc287100-0000-4000-8000-000000000001', 'fc287200-0000-4000-8000-000000000001',
   'delivery_platform', 'placed', 'delivery', 'platform_riders');

insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status)
values
  ('fc287500-0000-4000-8000-000000000001', 't280', 'p1', 'incoming', '01027446123', 'p1',
   now(), now(), 500, '01010075801', '027097080801', 'parsed');
insert into wallet_payment_claims
  (order_id, declared_reference, amount_piasters, status, expires_at, confirmed_at,
   inbound_message_id, match_kind)
values
  ('fc287300-0000-4000-8000-000000000001', '027097080801', 500, 'confirmed',
   now() + interval '10 minutes', now(), 'fc287500-0000-4000-8000-000000000001', 'reference');

-- 1. the vendor refuses after the customer paid: the money is owed back, and it
-- lands in the customer's balance instead of on Ali's cash list
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc287300-0000-4000-8000-000000000001', 'fc287400-0000-4000-8000-000000000001', 'rejected', 'vendor_staff');
select t_assert(
  (select coalesce(sum(amount_piasters), 0) from customer_balance_entries
    where user_id = 'fc28a000-0000-4000-8000-000000000002') = 500,
  'a refused order that was paid by wallet credits the customer balance');
select t_assert(
  (select count(*) from customer_balance_entries
    where user_id = 'fc28a000-0000-4000-8000-000000000002' and reason = 'refund_order') = 1,
  'one credit row, with the reason the screen turns into words');
select t_assert(
  (select refunded_at from wallet_payment_claims
    where order_id = 'fc287300-0000-4000-8000-000000000001') is not null,
  'and the claim is discharged, so it is off the list of what Ali still owes');
select t_assert(
  (select refund_note from wallet_payment_claims
    where order_id = 'fc287300-0000-4000-8000-000000000001') = 'credited to the customer balance',
  'the note says where the money went');
select t_assert(
  exists (select 1 from notifications
           where user_id = 'fc28a000-0000-4000-8000-000000000002'
             and type = 'wallet_credit'
             and text_key = 'wallet.credit_landed'
             and (params ->> 'amountPiasters')::bigint = 500),
  'he is told the moment it lands, with the amount in the message');

-- 2. the same fact twice pays once
-- The part is already terminal after section 1, and apply_order_event (0162)
-- refuses any event that would move a terminal part again: the replay cannot
-- even be recorded. That refusal is half the guarantee, so this asserts it and
-- then that the money did not move. A replay the schema accepted would be the
-- bug, not the thing to test for.
do $$
declare v_refused boolean := false;
begin
  begin
    insert into order_events (order_id, part_id, status_code, actor_role) values
      ('fc287300-0000-4000-8000-000000000001', 'fc287400-0000-4000-8000-000000000001', 'rejected', 'vendor_staff');
  exception when others then
    v_refused := true;
  end;
  if not v_refused then
    raise exception 'a second refusal event on a terminal part was accepted';
  end if;
end $$;
select t_assert(
  (select coalesce(sum(amount_piasters), 0) from customer_balance_entries
    where user_id = 'fc28a000-0000-4000-8000-000000000002') = 500,
  'a second refusal event on the same order does not credit again');

-- 3. card money goes back to the card, never to the balance
update payment_methods set active = true where code = 'card';
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status)
values
  ('fc287500-0000-4000-8000-000000000002', 't280', 'p2', 'incoming', '01027446123', 'p2',
   now(), now(), 700, '01010075802', '027097080802', 'parsed');
insert into wallet_payment_claims
  (order_id, declared_reference, amount_piasters, status, expires_at, confirmed_at,
   inbound_message_id, match_kind)
values
  ('fc287300-0000-4000-8000-000000000002', '027097080802', 700, 'confirmed',
   now() + interval '10 minutes', now(), 'fc287500-0000-4000-8000-000000000002', 'reference');
-- the method moves after the claim exists: a claim on an order already marked
-- paid by card is refused, and rightly so
update orders set payment_method = 'card' where id = 'fc287300-0000-4000-8000-000000000002';
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fc287300-0000-4000-8000-000000000002', 'fc287400-0000-4000-8000-000000000002', 'rejected', 'vendor_staff');
select t_assert(
  (select coalesce(sum(amount_piasters), 0) from customer_balance_entries
    where user_id = 'fc28a000-0000-4000-8000-000000000002') = 500,
  'a card order that is refused credits nothing: card money goes back to the card');
update payment_methods set active = false where code = 'card';

-- 4. a transfer that arrived for a cancelled order is money owed back, and it
-- names the customer through the order it was meant for
update orders set cancelled_at = now() where id = 'fc287300-0000-4000-8000-000000000003';
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status)
values
  ('fc287500-0000-4000-8000-000000000003', 't280', 'p3', 'incoming', '01027446123', 'p3',
   now() - interval '1 hour', now() - interval '1 hour', 900, '01010075803', '027097080803', 'parsed');
update inbound_wallet_messages
   set refund_owed_at = now(), refund_order_id = 'fc287300-0000-4000-8000-000000000003'
 where id = 'fc287500-0000-4000-8000-000000000003';
select t_assert(
  (select coalesce(sum(amount_piasters), 0) from customer_balance_entries
    where user_id = 'fc28a000-0000-4000-8000-000000000002') = 1400,
  'a transfer with no live order credits the customer it names');
select t_assert(
  (select refunded_at from inbound_wallet_messages
    where id = 'fc287500-0000-4000-8000-000000000003') is not null,
  'and that transfer leaves the cash list');

-- 5. money with nobody behind it stays on Ali's cash list
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status)
values
  ('fc287500-0000-4000-8000-000000000004', 't280', 'p4', 'incoming', '01027446123', 'p4',
   now() - interval '1 hour', now() - interval '1 hour', 300, '01010075804', '027097080804', 'parsed');
update inbound_wallet_messages set refund_owed_at = now()
 where id = 'fc287500-0000-4000-8000-000000000004';
select t_assert(
  (select count(*) from customer_balance_entries where source_id = 'fc287500-0000-4000-8000-000000000004') = 0,
  'a transfer that names no order credits nobody');
select t_assert(
  (select refunded_at from inbound_wallet_messages
    where id = 'fc287500-0000-4000-8000-000000000004') is null,
  'and it stays on the list Ali sends back by hand');

-- 6. the balance can never go below zero
create or replace function t_fails_280(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_280(text, text) to authenticated, anon;

select t_assert(
  t_fails_280($q$insert into customer_balance_entries (user_id, amount_piasters, reason)
                 values ('fc28a000-0000-4000-8000-000000000002', -1401, 'order_payment')$q$, '22023'),
  'a debit larger than the balance is refused');

-- 7. the customer reads his own statement and nobody else's
select t_as_authenticated('fc28a000-0000-4000-8000-000000000002');
select t_assert(
  (customer_balance_statement() ->> 'balancePiasters')::bigint = 1400,
  'the customer reads his own balance');
select t_assert(
  jsonb_array_length(customer_balance_statement() -> 'rows') = 2,
  'and the rows it is made of');
select t_assert(
  (customer_balance_statement() -> 'rows' -> 0 ->> 'reason') is not null,
  'each row says why');
select t_as_authenticated('fc28a000-0000-4000-8000-000000000003');
select t_assert(
  (customer_balance_statement() ->> 'balancePiasters')::bigint = 0,
  'another customer reads his own empty balance, not this one');
select t_as_anon();
select t_assert(
  t_fails_280($q$select customer_balance_statement()$q$, '42501'),
  'a guest cannot read a balance');
select t_assert(
  t_fails_280($q$select customer_balance_piasters('fc28a000-0000-4000-8000-000000000002')$q$, '42501'),
  'and nobody can name another customer to the internal read');
reset role;
rollback;
