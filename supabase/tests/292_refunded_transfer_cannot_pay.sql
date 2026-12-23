-- 0288/0290: the balance refunds what was borne, and a refunded transfer is spent.
-- Rolls back. Ids use fc292.
reset role;
begin;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values
  ('fc292000-0000-4000-8000-000000000001'),
  ('fc292000-0000-4000-8000-000000000002'),
  ('fc292000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc292000-0000-4000-8000-000000000001', 'google', true, 'T288 Customer', '01000028801'),
  ('fc292000-0000-4000-8000-000000000002', 'google', true, 'T288 Rider', '01000028802'),
  ('fc292000-0000-4000-8000-000000000003', 'google', true, 'T288 Admin', '01000028803');
insert into user_roles (user_id, role, status) values
  ('fc292000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fc292000-0000-4000-8000-000000000003', 'admin', 'approved');
insert into riders (user_id) values ('fc292000-0000-4000-8000-000000000002');
insert into vendors (id, type_code, slug, name, status) values
  ('fc292100-0000-4000-8000-000000000001', 'restaurant', 't288-a', '{"en": "A"}', 'active'),
  ('fc292100-0000-4000-8000-000000000002', 'restaurant', 't288-b', '{"en": "B"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, prep_time_min, phones) values
  ('fc292200-0000-4000-8000-000000000001', 'fc292100-0000-4000-8000-000000000001',
   'A', 'Street', 20, array['01111111111']),
  ('fc292200-0000-4000-8000-000000000002', 'fc292100-0000-4000-8000-000000000002',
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
-- 0290: a transfer whose money already went back cannot pay an order. Rolls back.
-- 5. a transfer whose money went back cannot pay an order
reset role;
select set_config('request.jwt.claims', '', true);
insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc292300-0000-4000-8000-000000000003', 'fc292000-0000-4000-8000-000000000001', 'cash', 700, now());
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   refund_owed_at, refunded_at)
values
  ('fc292500-0000-4000-8000-000000000001', 't288', 'r1', 'incoming', '01025846123', 'r1',
   now(), now(), 700, '01010028801', '027097078801', 'parsed', 'arabic',
   now() - interval '1 hour', now() - interval '50 minutes');
insert into wallet_payment_claims (order_id, declared_reference, amount_piasters, status, expires_at)
values ('fc292300-0000-4000-8000-000000000003', '027097078801', 700, 'declared',
        now() + interval '10 minutes');
select t_assert(
  (match_wallet_message('fc292500-0000-4000-8000-000000000001') ->> 'why') = 'already_refunded',
  'the matcher refuses a transfer that was already paid back');
select t_assert(
  (select status from inbound_wallet_messages where id = 'fc292500-0000-4000-8000-000000000001') = 'unmatched',
  'and the message stays where it is, not matched');

insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status, parse_template,
   refund_owed_at, refunded_at)
values
  ('fc292500-0000-4000-8000-000000000002', 't288', 'r2', 'incoming', '01025846123', 'r2',
   now(), now(), 700, '01010028802', '027097078802', 'parsed', 'arabic',
   now() - interval '1 hour', now() - interval '50 minutes');
select t_as_authenticated('fc292000-0000-4000-8000-000000000003');
select t_assert(
  t_fails_288($q$select admin_attach_wallet_message(
    'fc292500-0000-4000-8000-000000000002', 'fc292300-0000-4000-8000-000000000003', 700)$q$, '22023'),
  'and an admin cannot attach one by hand either');

reset role;
select set_config('request.jwt.claims', '', true);
select t_as_authenticated('fc292000-0000-4000-8000-000000000001');
select t_assert(
  (submit_wallet_payment('fc292300-0000-4000-8000-000000000003', '027097078801', 700)
     ->> 'status') = 'used',
  'and the checkout tells the customer the code is spent rather than showing an error');
-- the switch goes back off: the project ships it off, and a later file asserts
-- that, so a file that turns it on is the one that puts it back
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
rollback;
