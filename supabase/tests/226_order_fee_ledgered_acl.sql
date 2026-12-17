-- 0226: order_fee_ledgered answers the API roles nothing, and still answers the
-- rider's card.
--
-- Two halves. The ACL: anon and authenticated cannot execute it, and the owner
-- still can. The behaviour: rider_card_json, which is the function that reads it
-- for the rider, still returns the right figure through its SECURITY DEFINER
-- chain - the cash to collect drops by exactly the 2500 fee the moment the fee
-- is ledgered, which is the answer this function exists to give.
--
-- Rolls back; ids use fc26.
reset role;
begin;

insert into auth.users (id) values
  ('fc260000-0000-4000-8000-000000000002'),
  ('fc260000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fc260000-0000-4000-8000-000000000002', 'google', true, 'Customer 26', '01000026002', 'c26@test.example'),
  ('fc260000-0000-4000-8000-000000000003', 'google', true, 'Rider 26', '01000026003', 'r26@test.example');
insert into user_roles (user_id, role, status) values
  ('fc260000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id) values ('fc260000-0000-4000-8000-000000000003');
insert into vendors (id, type_code, slug, name, status) values
  ('fc261000-0000-4000-8000-00000000000a', 'restaurant', 'rf26',
   '{"ar": "أ", "en": "Vendor 26"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fc262000-0000-4000-8000-00000000000a', 'fc261000-0000-4000-8000-00000000000a',
   '{"ar": "فرع", "en": "Branch"}', '{"ar": "شارع", "en": "Street"}', array['01000000007']);
insert into items (id, vendor_id, name, needs_preparation) values
  ('fc263000-0000-4000-8000-00000000000a', 'fc261000-0000-4000-8000-00000000000a',
   '{"en": "Platter"}', true);
insert into orders (id, settings_snapshot, customer_id, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone)
values ('fc265000-0000-4000-8000-00000000000a', '{"commission_pct":20}',
        'fc260000-0000-4000-8000-000000000002', 8000, 2500, 10500, 'Street 1', '01000026002');
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                         rider_id, commission_pct, status_code)
values ('fc264000-0000-4000-8000-00000000000a', 'fc265000-0000-4000-8000-00000000000a',
        'fc261000-0000-4000-8000-00000000000a', 'fc262000-0000-4000-8000-00000000000a',
        'delivery_platform', 8000, 'fc260000-0000-4000-8000-000000000003', 20, 'on_the_way');
insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('fc264000-0000-4000-8000-00000000000a', 'fc263000-0000-4000-8000-00000000000a',
   '{"en": "Platter"}', 1, 8000, 8000);

-- 1. the ACL: the API roles answer nothing, the owner answers
select t_assert(not has_function_privilege('anon',
    'public.order_fee_ledgered(uuid)', 'EXECUTE'),
  'anon cannot execute order_fee_ledgered');
select t_assert(not has_function_privilege('authenticated',
    'public.order_fee_ledgered(uuid)', 'EXECUTE'),
  'a signed-in caller cannot execute it either');
select t_assert(has_function_privilege(
    (select p.proowner::regrole from pg_proc p where p.proname = 'order_fee_ledgered')::text,
    'public.order_fee_ledgered(uuid)', 'EXECUTE'),
  'the owner still can, which is what every caller path runs as');
select t_assert((select count(*) from pg_proc
  where proname = 'order_fee_ledgered' and pronargs = 1) = 1,
  'and there is still exactly one order_fee_ledgered, on the same signature');

-- 2. the rider's card still gets its answer, as the rider
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc260000-0000-4000-8000-000000000003"}', false);
create temp table card_before as
  select rider_card_json('fc264000-0000-4000-8000-00000000000a') as j;
reset role;
select t_assert((select (j ->> 'delivery_fee_collected')::boolean from card_before) = false,
  'the card says the fee is not collected yet');
select t_assert((select (j ->> 'cash_to_collect_piasters')::bigint from card_before) = 10500,
  'and the rider is to collect the food and the 2500 fee: 10500');

-- the fee is ledgered, as the delivery or a refusal would
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount)
values ('customer', 'fc260000-0000-4000-8000-000000000002',
        'fc265000-0000-4000-8000-00000000000a', 'refusal_fee', 2500);
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc260000-0000-4000-8000-000000000003"}', false);
create temp table card_after as
  select rider_card_json('fc264000-0000-4000-8000-00000000000a') as j;
reset role;
select t_assert((select (j ->> 'delivery_fee_collected')::boolean from card_after) = true,
  'now the card says the fee is collected');
select t_assert((select (j ->> 'cash_to_collect_piasters')::bigint from card_after) = 8000,
  'and the rider collects the food alone: 8000');
select t_assert((select (b.j ->> 'cash_to_collect_piasters')::bigint
                  - (a.j ->> 'cash_to_collect_piasters')::bigint
                   from card_before b, card_after a) = 2500,
  'the card moved by exactly the fee, 2500: the definer chain still reaches the function');
rollback;
