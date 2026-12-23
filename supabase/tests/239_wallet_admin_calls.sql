-- 0239: what a customer may declare, and the three calls an admin makes.
-- Rolls back.
reset role;
begin;
-- the single-session runner can hand this file the claims the previous test
-- left set; nothing below is meant to run as a signed-in user yet
select set_config('request.jwt.claims', '', true);
-- declaring a payment is the customer-facing field, and everything a customer
-- sees is behind the switch (0247, 0253), so it is on for this file
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';

insert into auth.users (id) values
  ('fc239000-0000-4000-8000-000000000001'),
  ('fc239000-0000-4000-8000-000000000002'),
  ('fc239000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc239000-0000-4000-8000-000000000001', 'google', true, 'T238 Admin', '01000023801'),
  ('fc239000-0000-4000-8000-000000000002', 'google', true, 'T238 Customer', '01000023802'),
  ('fc239000-0000-4000-8000-000000000003', 'google', true, 'T238 Stranger', '01000023803');
insert into user_roles (user_id, role, status) values
  ('fc239000-0000-4000-8000-000000000001', 'admin', 'approved');

insert into orders (id, customer_id, payment_method, total_payable, placed_at) values
  ('fc239100-0000-4000-8000-000000000001', 'fc239000-0000-4000-8000-000000000002', 'cash', 750, now()),
  ('fc239100-0000-4000-8000-000000000002', 'fc239000-0000-4000-8000-000000000002', 'cash', 750, now());

insert into inbound_wallet_messages
  (id, device_id, message_id, kind, payee_wallet, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_payer_wallet, parsed_reference, parse_status)
values
  ('fc239200-0000-4000-8000-000000000001', 'dev', 'a1', 'incoming', '01025846123', 'raw one', now(), now(),
   750, '01010073990', '027097061340', 'parsed'),
  ('fc239200-0000-4000-8000-000000000002', 'dev', 'a2', 'incoming', '01025846123', 'raw two', now(), now(),
   750, '01010073991', '027097061341', 'parsed'),
  ('fc239200-0000-4000-8000-000000000003', 'dev', 'a3', 'incoming', '01025846123', 'raw three', now(), now(),
   750, '01010073992', '027097061342', 'parsed');

create or replace function t_fails_238(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_238(text, text) to authenticated;

-- the customer declares the transaction number, typed with spaces
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc239000-0000-4000-8000-000000000002"}', false);
select t_assert(
  (declare_wallet_payment('fc239100-0000-4000-8000-000000000001', '0270 9706 1340', '0101 007 3990')
   ->> 'reference') = '027097061340',
  'a reference typed with spaces is stored as digits');

-- a stranger cannot declare a payment on somebody else's order
select set_config('request.jwt.claims', '{"sub":"fc239000-0000-4000-8000-000000000003"}', false);
select t_assert(
  t_fails_238($q$select declare_wallet_payment('fc239100-0000-4000-8000-000000000002', '027097061341')$q$, '42501'),
  'a stranger cannot declare a payment on an order that is not theirs');

-- the queue is admin-only
select t_assert(t_fails_238($q$select admin_wallet_inbound(null, 50)$q$, '42501'),
  'a customer cannot read the inbound queue');

-- the admin attaches the message to the order the customer declared
select set_config('request.jwt.claims', '{"sub":"fc239000-0000-4000-8000-000000000001"}', false);
select t_assert(
  (admin_wallet_inbound(null, 50) -> 'rows' -> 0) is not null,
  'the admin sees the queue');
select t_assert(
  (admin_attach_wallet_message('fc239200-0000-4000-8000-000000000001',
                               'fc239100-0000-4000-8000-000000000001') ->> 'ok')::boolean,
  'the admin attaches a message to an order');
select t_assert(
  (select status from wallet_payment_claims where order_id = 'fc239100-0000-4000-8000-000000000001') = 'confirmed',
  'the claim that order already had is the one confirmed');
select t_assert(
  (select match_kind from inbound_wallet_messages where id = 'fc239200-0000-4000-8000-000000000001') = 'manual',
  'the record says a person decided it');

-- the same message cannot pay a second order
select t_assert(
  t_fails_238($q$select admin_attach_wallet_message('fc239200-0000-4000-8000-000000000001',
                                                    'fc239100-0000-4000-8000-000000000002')$q$, '22023'),
  'a message already paying one order cannot be attached to another');
-- and an order cannot be paid twice
select t_assert(
  t_fails_238($q$select admin_attach_wallet_message('fc239200-0000-4000-8000-000000000002',
                                                    'fc239100-0000-4000-8000-000000000001')$q$, '22023'),
  'an order already paid cannot take a second message');

-- dismissing needs a reason, and a dismissed message is not attachable
select t_assert(t_fails_238($q$select admin_dismiss_wallet_message('fc239200-0000-4000-8000-000000000003', '  ')$q$, '22023'),
  'a dismissal without a reason is refused');
select t_assert(
  (admin_dismiss_wallet_message('fc239200-0000-4000-8000-000000000003', 'a transfer to the wrong wallet') ->> 'ok')::boolean,
  'the admin dismisses a message with a reason');
select t_assert(
  (select dismissed_reason from inbound_wallet_messages where id = 'fc239200-0000-4000-8000-000000000003')
  = 'a transfer to the wrong wallet',
  'the reason is kept with the row');
select t_assert(
  t_fails_238($q$select admin_attach_wallet_message('fc239200-0000-4000-8000-000000000003',
                                                    'fc239100-0000-4000-8000-000000000002')$q$, '22023'),
  'a dismissed message is not a payment');

-- a confirmed order cannot be re-declared by its customer
select set_config('request.jwt.claims', '{"sub":"fc239000-0000-4000-8000-000000000002"}', false);
select t_assert(
  t_fails_238($q$select declare_wallet_payment('fc239100-0000-4000-8000-000000000001', '027097061343')$q$, '22023'),
  'a paid order cannot be declared again');

-- which reader read a row is on the row, and the queue can be narrowed to it
reset role;
select set_config('request.jwt.claims', '', true);
update inbound_wallet_messages set parse_template = 'arabic'
 where id = 'fc239200-0000-4000-8000-000000000001';
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, raw_text, received_at, message_at,
   parsed_amount_piasters, parsed_reference, parse_status, parse_template)
values ('fc239200-0000-4000-8000-0000000000ee', 'dev', 'en1', 'incoming',
        'May 26, 2026 6:43:39 PM: Received EGP300 ... Ref: 020340914991', now(), now(),
        30000, '020340914991', 'parsed', 'english');
insert into inbound_wallet_messages
  (id, device_id, message_id, kind, raw_text, received_at, message_at, parse_status, parse_template)
values ('fc239200-0000-4000-8000-0000000000ff', 'dev', 'xx1', 'unknown',
        'something nobody could read', now(), now(), 'unparsed', 'unknown');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc239000-0000-4000-8000-000000000001"}', false);
select t_assert(
  jsonb_array_length(admin_wallet_inbound(null, 100, 'english') -> 'rows') = 1,
  'the queue can be narrowed to the English reader');
select t_assert(
  (admin_wallet_inbound(null, 100, 'english') -> 'rows' -> 0 ->> 'template') = 'english',
  'and the row says which reader read it');
-- the unknown filter is every row nobody could read, including rows written
-- before the column existed (which are null)
select t_assert(
  not exists (select 1
                from jsonb_to_recordset(admin_wallet_inbound('unmatched', 100, 'unknown') -> 'rows')
                     as x(id uuid, template text)
               where template is distinct from 'unknown'),
  'the unknown filter returns only rows that name no reader');
select t_assert(
  exists (select 1
            from jsonb_to_recordset(admin_wallet_inbound('unmatched', 100, 'unknown') -> 'rows')
                 as x(id uuid)
           where id = 'fc239200-0000-4000-8000-0000000000ff'),
  'and it includes the message nobody could read');
select t_assert(
  not exists (select 1
                from jsonb_to_recordset(admin_wallet_inbound('unmatched', 100, 'unknown') -> 'rows')
                     as x(id uuid)
               where id = 'fc239200-0000-4000-8000-0000000000ee'),
  'and never the English one');
-- every row names a reader, so a blank never reaches the screen
select t_assert(
  (select bool_and(template = 'unknown' or template in ('arabic', 'english'))
     from jsonb_to_recordset(admin_wallet_inbound(null, 100) -> 'rows')
          as x(template text)),
  'every row in the queue names a reader, and an old one names unknown');

-- the switch goes back off: the project ships it off, and a later file asserts
-- that, so a file that turns it on is the one that puts it back
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
rollback;
