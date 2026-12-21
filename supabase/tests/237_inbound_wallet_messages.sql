-- 0237: one message is one row, a retry is not a second one, and only an admin
-- can read the queue. Rolls back; the ids are used by no other file.
reset role;
begin;
-- the single-session runner can hand this file the claims the previous test
-- left set; nothing below is meant to run as a signed-in user yet
select set_config('request.jwt.claims', '', true);

insert into auth.users (id) values
  ('fc237000-0000-4000-8000-000000000001'),
  ('fc237000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc237000-0000-4000-8000-000000000001', 'google', true, 'T236 Admin', '01000023601'),
  ('fc237000-0000-4000-8000-000000000002', 'google', true, 'T236 Customer', '01000023602');
insert into user_roles (user_id, role, status) values
  ('fc237000-0000-4000-8000-000000000001', 'admin', 'approved');

-- the same envelope the gateway retries for two days lands once
insert into inbound_wallet_messages (device_id, message_id, kind, raw_text, parsed_amount_piasters, parse_status)
values ('dev-a', 'msg-1', 'incoming', 'first delivery', 500, 'parsed');
select t_assert(
  (select count(*) from inbound_wallet_messages where device_id = 'dev-a' and message_id = 'msg-1') = 1,
  'a message is stored once');

insert into inbound_wallet_messages (device_id, message_id, kind, raw_text, parsed_amount_piasters, parse_status)
values ('dev-a', 'msg-1', 'incoming', 'first delivery', 500, 'parsed')
on conflict (device_id, message_id) do nothing;
select t_assert(
  (select count(*) from inbound_wallet_messages where device_id = 'dev-a' and message_id = 'msg-1') = 1,
  'a retried envelope with the same device and message id adds no row');

-- the same message id on another device is another message, which is why the
-- key is the pair and not the id
insert into inbound_wallet_messages (device_id, message_id, kind, raw_text, parsed_amount_piasters, parse_status)
values ('dev-b', 'msg-1', 'incoming', 'a different phone, a reused id', 700, 'parsed');
select t_assert(
  (select count(*) from inbound_wallet_messages where message_id = 'msg-1') = 2,
  'the same message id on a second device is a second message');

-- true when the statement went through, false when the database refused it
create or replace function t_try_236(p_sql text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return true;
exception when others then
  return false;
end $f$;

-- a message cannot be the proof for two orders
insert into orders (id, customer_id, payment_method, total_payable, placed_at)
values ('fc237100-0000-4000-8000-000000000001', 'fc237000-0000-4000-8000-000000000002', 'cash', 500, now());
update inbound_wallet_messages
   set status = 'matched', matched_order_id = 'fc237100-0000-4000-8000-000000000001',
       match_kind = 'manual', matched_at = now()
 where device_id = 'dev-a' and message_id = 'msg-1';
insert into orders (id, customer_id, payment_method, total_payable, placed_at)
values ('fc237100-0000-4000-8000-000000000002', 'fc237000-0000-4000-8000-000000000002', 'cash', 500, now());
select t_assert(
  not t_try_236($q$update inbound_wallet_messages
                   set matched_order_id = 'fc237100-0000-4000-8000-000000000002'
                 where device_id = 'dev-a' and message_id = 'msg-1'$q$),
  'a message already paying one order cannot be pointed at a second');

-- a customer cannot read the queue; an admin can
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc237000-0000-4000-8000-000000000002"}', false);
select t_assert((select count(*) from inbound_wallet_messages) = 0,
  'a signed-in customer sees no inbound messages');
select set_config('request.jwt.claims', '{"sub":"fc237000-0000-4000-8000-000000000001"}', false);
select t_assert((select count(*) from inbound_wallet_messages) >= 2,
  'an admin sees the queue');

rollback;
