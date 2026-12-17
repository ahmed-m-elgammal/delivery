-- 0227: the refusal money writer refuses a part that is not at the door.
--
-- record_refusal_ledger trusted its caller: it had no state check of its own, so
-- called directly on a part still at 'placed' it wrote the fee, the commission
-- and the food both ways for a bag that never left the shop. This file drives
-- both directions, because a guard that blocks everything is as wrong as no
-- guard: the raise has to fire on the part that is not at the door, and the money
-- has to still be written, with its amounts, on the part that is.
--
-- Rolls back; ids use fc28.
reset role;
begin;

insert into auth.users (id) values
  ('fc280000-0000-4000-8000-000000000002'),
  ('fc280000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fc280000-0000-4000-8000-000000000002', 'google', true, 'Customer 28', '01000028002', 'c28@test.example'),
  ('fc280000-0000-4000-8000-000000000003', 'google', true, 'Rider 28', '01000028003', 'r28@test.example');
insert into user_roles (user_id, role, status) values
  ('fc280000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id) values ('fc280000-0000-4000-8000-000000000003');
insert into vendors (id, type_code, slug, name, status) values
  ('fc281000-0000-4000-8000-00000000000a', 'restaurant', 'rf28',
   '{"ar": "أ", "en": "Vendor 28"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fc282000-0000-4000-8000-00000000000a', 'fc281000-0000-4000-8000-00000000000a',
   '{"ar": "فرع", "en": "Branch"}', '{"ar": "شارع", "en": "Street"}', array['01000000009']);
insert into items (id, vendor_id, name, needs_preparation) values
  ('fc283000-0000-4000-8000-00000000000a', 'fc281000-0000-4000-8000-00000000000a',
   '{"en": "Platter"}', true);

create or replace function t_o28(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;

-- one order, one part, at whatever state the case needs: 2500 fee at 20%, so the
-- commission is 500 and the trip is 2000
create or replace function t_case_28(p_order uuid, p_part uuid, p_status text,
                                     p_rider uuid, p_fulfilment text default 'delivery')
returns void language plpgsql as $f$
begin
  insert into orders (id, settings_snapshot, customer_id, items_total, delivery_fee_total,
                      total_payable, address_line, address_phone)
  values (p_order, '{"commission_pct":20}', 'fc280000-0000-4000-8000-000000000002',
          8000, 2500, 10500, 'Street 1', '01000028002');
  insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                           rider_id, commission_pct, status_code, fulfilment)
  values (p_part, p_order, 'fc281000-0000-4000-8000-00000000000a',
          'fc282000-0000-4000-8000-00000000000a', 'delivery_platform', 8000,
          p_rider, 20, p_status, p_fulfilment);
  insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total)
  values (p_part, 'fc283000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 8000, 8000);
end $f$;

-- 1. the part the tester asked about: still New, no rider, nothing delivered
select t_case_28('fc285000-0000-4000-8000-00000000000a', 'fc284000-0000-4000-8000-00000000000a',
                 'placed', null);
select t_assert(t_o28($q$select record_refusal_ledger('fc284000-0000-4000-8000-00000000000a')$q$)
  = 'outcome:wrong_step',
  'a part still at placed with no rider raises, with 0214''s own code so nothing downstream learns a new error');
select t_assert(not exists (select 1 from ledger_entries
  where order_id = 'fc285000-0000-4000-8000-00000000000a'),
  'and writes no row at all: not the 2500 fee, not the 500 commission, not the 8000 of food either way');

-- 2. the same state with a rider: the guard is about the state, not the rider
select t_case_28('fc285000-0000-4000-8000-00000000000b', 'fc284000-0000-4000-8000-00000000000b',
                 'placed', 'fc280000-0000-4000-8000-000000000003');
select t_assert(t_o28($q$select record_refusal_ledger('fc284000-0000-4000-8000-00000000000b')$q$)
  = 'outcome:wrong_step', 'a part at placed raises even when a rider is assigned');
select t_assert(not exists (select 1 from ledger_entries
  where order_id = 'fc285000-0000-4000-8000-00000000000b'),
  'and still writes nothing');

-- 3. the legitimate case: the rider is at the door, and the money is written
select t_case_28('fc285000-0000-4000-8000-00000000000c', 'fc284000-0000-4000-8000-00000000000c',
                 'on_the_way', 'fc280000-0000-4000-8000-000000000003');
select t_assert(t_o28($q$select record_refusal_ledger('fc284000-0000-4000-8000-00000000000c')$q$)
  = 'ok', 'a part at the door writes its money');
select t_assert((select amount from ledger_entries
  where order_id = 'fc285000-0000-4000-8000-00000000000c' and entry_type = 'refusal_fee') = 2500,
  'the customer owes the 2500 fee');
select t_assert((select amount from ledger_entries
  where order_id = 'fc285000-0000-4000-8000-00000000000c' and entry_type = 'platform_fee') = 500,
  'the commission with it is 500');
select t_assert((select amount from ledger_entries
  where part_id = 'fc284000-0000-4000-8000-00000000000c'
    and entry_type = 'refusal_food_due' and account_type = 'vendor') = 8000,
  'the vendor is paid its 8000');
select t_assert((select amount from ledger_entries
  where part_id = 'fc284000-0000-4000-8000-00000000000c'
    and entry_type = 'refusal_food_due' and account_type = 'customer') = 8000,
  'the customer owes that food');
select t_assert((select amount from ledger_entries
  where part_id = 'fc284000-0000-4000-8000-00000000000c'
    and entry_type = 'rider_earning') = -2000,
  'and the rider keeps the trip, -2000 as 0213 writes it');
select t_assert((select count(*) from ledger_entries
  where order_id = 'fc285000-0000-4000-8000-00000000000c') = 5,
  'five rows on a part with a rider: the fee, its commission, the food both ways and the trip');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc285000-0000-4000-8000-00000000000c' and account_type = 'customer') = 10500,
  'the customer is 10500 out: 2500 fee and 8000 food');

-- 4. the agreed early return still returns: a pickup part writes nothing, and
-- does not raise either, because a pickup refusal never ledgers money (0213)
select t_case_28('fc285000-0000-4000-8000-00000000000d', 'fc284000-0000-4000-8000-00000000000d',
                 'ready_for_pickup', null, 'pickup');
select t_assert(t_o28($q$select record_refusal_ledger('fc284000-0000-4000-8000-00000000000d')$q$)
  = 'ok', 'a pickup part at the counter returns quietly');
select t_assert(not exists (select 1 from ledger_entries
  where order_id = 'fc285000-0000-4000-8000-00000000000d'),
  'and writes no row, which is 0213''s agreed rule for pickup');
rollback;
