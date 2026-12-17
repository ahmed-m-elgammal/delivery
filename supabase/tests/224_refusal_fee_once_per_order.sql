-- 0224: "the order's fee is already charged" is one question, and the guard has
-- to ask the index's version of it.
--
-- Two defects, both about order_fee_ledgered, both driven here with amounts.
--
--   1. The guard summed the order's fee rows and asked whether the sum was
--      something other than zero; ledger_entries_refusal_fee_once_per_order asks
--      whether a forward refusal_fee row exists. They disagree the moment a
--      correction reverses the fee: the ledger is append-only, so the forward row
--      stays with reverses_entry_id null, the sum goes to zero, the guard says
--      "not charged", and the next refused part of that order tries a second
--      forward refusal_fee and is refused by the index with 23505. The refusal
--      rolls back and the rider at the door cannot record it at all.
--   2. The guard could not see a fee borne by the rider. 0213 writes that as an
--      `adjustment` row, which the sum never counted, so with a payer rule
--      putting the delivery fee on the rider the order's fee was chargeable
--      again and the next refused part charged the customer a second one: 5000
--      piasters for a 2500 fee.
--
-- Rolls back; ids use fc24.
reset role;
begin;

insert into auth.users (id) values
  ('fc240000-0000-4000-8000-000000000001'),
  ('fc240000-0000-4000-8000-000000000002'),
  ('fc240000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fc240000-0000-4000-8000-000000000001', 'google', true, 'Admin 24', '01000024001', 'a24@test.example'),
  ('fc240000-0000-4000-8000-000000000002', 'google', true, 'Customer 24', '01000024002', 'c24@test.example'),
  ('fc240000-0000-4000-8000-000000000003', 'google', true, 'Rider 24', '01000024003', 'r24@test.example');
insert into user_roles (user_id, role, status) values
  ('fc240000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fc240000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id) values ('fc240000-0000-4000-8000-000000000003');
insert into vendors (id, type_code, slug, name, status) values
  ('fc241000-0000-4000-8000-00000000000a', 'restaurant', 'rf24a',
   '{"ar": "أ", "en": "Vendor 24a"}', 'active'),
  ('fc241000-0000-4000-8000-00000000000b', 'restaurant', 'rf24b',
   '{"ar": "ب", "en": "Vendor 24b"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fc242000-0000-4000-8000-00000000000a', 'fc241000-0000-4000-8000-00000000000a',
   '{"ar": "فرع", "en": "Branch A"}', '{"ar": "شارع", "en": "Street"}', array['01000000004']),
  ('fc242000-0000-4000-8000-00000000000b', 'fc241000-0000-4000-8000-00000000000b',
   '{"ar": "فرع", "en": "Branch B"}', '{"ar": "شارع", "en": "Street"}', array['01000000005']);
insert into items (id, vendor_id, name, needs_preparation) values
  ('fc243000-0000-4000-8000-00000000000a', 'fc241000-0000-4000-8000-00000000000a',
   '{"en": "Platter"}', true),
  ('fc243000-0000-4000-8000-00000000000c', 'fc241000-0000-4000-8000-00000000000b',
   '{"en": "Platter"}', true);

create or replace function t_o24(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_o24(text) to authenticated;

-- one order, two shops, one rider, one delivery fee of 2500 at 20%: the trip is
-- 2000 to the rider, written negative as 0213 writes it
create or replace function t_order_24(p_order uuid, p_part_a uuid, p_part_b uuid)
returns void language plpgsql as $f$
begin
  insert into orders (id, settings_snapshot, customer_id, items_total, delivery_fee_total,
                      total_payable, address_line, address_phone)
  values (p_order, '{"commission_pct":20}', 'fc240000-0000-4000-8000-000000000002',
          16000, 2500, 18500, 'Street 1', '01000024002');
  insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                           rider_id, commission_pct, status_code)
  values (p_part_a, p_order, 'fc241000-0000-4000-8000-00000000000a',
          'fc242000-0000-4000-8000-00000000000a', 'delivery_platform', 8000,
          'fc240000-0000-4000-8000-000000000003', 20, 'on_the_way'),
         (p_part_b, p_order, 'fc241000-0000-4000-8000-00000000000b',
          'fc242000-0000-4000-8000-00000000000b', 'delivery_platform', 8000,
          'fc240000-0000-4000-8000-000000000003', 20, 'on_the_way');
  insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total)
  values (p_part_a, 'fc243000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 8000, 8000),
         (p_part_b, 'fc243000-0000-4000-8000-00000000000c', '{"en": "Platter"}', 1, 8000, 8000);
end $f$;

-- 1. the fee moved off the customer by a correction, then the other part refused
select t_order_24('fc245000-0000-4000-8000-00000000000a',
  'fc244000-0000-4000-8000-00000000000a', 'fc244000-0000-4000-8000-00000000000b');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc240000-0000-4000-8000-000000000003"}', false);
select t_assert(t_o24($q$select order_part_outcome(
    (select id from order_parts where order_id = 'fc245000-0000-4000-8000-00000000000a'
       and vendor_id = 'fc241000-0000-4000-8000-00000000000a'),
    'refused', 'wrong_item')$q$) = 'ok', 'the first shop is refused, and charges the customer the fee');
reset role;
select t_assert((select amount from ledger_entries
  where order_id = 'fc245000-0000-4000-8000-00000000000a' and entry_type = 'refusal_fee') = 2500,
  'the customer bears the 2500 fee');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc240000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o24($q$select admin_change_outcome(
    (select id from order_parts where order_id = 'fc245000-0000-4000-8000-00000000000a'
       and vendor_id = 'fc241000-0000-4000-8000-00000000000a'),
    'wrong_item', 'platform', 'customer')$q$) = 'ok',
  'the admin moves that fee to the platform, so nobody is charged it');
reset role;
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc245000-0000-4000-8000-00000000000a' and entry_type = 'refusal_fee') = 0,
  'the fee nets to zero on the order');
select t_assert((select count(*) from ledger_entries
  where order_id = 'fc245000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_fee' and reverses_entry_id is null) = 1,
  'and its forward row is still in the ledger, reversed, which is what the index counts');
-- the defect: this refused with 23505 on ledger_entries_refusal_fee_once_per_order
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc240000-0000-4000-8000-000000000003"}', false);
select t_assert(t_o24($q$select order_part_outcome(
    (select id from order_parts where order_id = 'fc245000-0000-4000-8000-00000000000a'
       and vendor_id = 'fc241000-0000-4000-8000-00000000000b'),
    'refused', 'wrong_item')$q$) = 'ok',
  'the second shop can still be refused: the rider at the door records it');
reset role;
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc245000-0000-4000-8000-00000000000a' and entry_type = 'refusal_fee') = 0,
  'and the fee is not charged a second time: still zero');
select t_assert((select count(*) from ledger_entries
  where order_id = 'fc245000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_fee') = 2,
  'the only fee rows are the forward one and the one reversal');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc245000-0000-4000-8000-00000000000a'
    and account_type = 'customer' and entry_type = 'refusal_food_due') = 16000,
  'the customer still owes both shops'' food, 16000, and no fee with it');

-- 2. the fee borne by the rider, then the other part refused: one fee, not two
select t_order_24('fc245000-0000-4000-8000-00000000000b',
  'fc244000-0000-4000-8000-00000000000c', 'fc244000-0000-4000-8000-00000000000d');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc240000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o24($q$select admin_set_refusal_payer('damaged', 'delivery_fee', 'any', 'rider')$q$)
  = 'ok', 'a payer rule puts the delivery fee on the rider');
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc240000-0000-4000-8000-000000000003"}', false);
select t_assert(t_o24($q$select order_part_outcome(
    (select id from order_parts where order_id = 'fc245000-0000-4000-8000-00000000000b'
       and vendor_id = 'fc241000-0000-4000-8000-00000000000a'),
    'refused', 'damaged')$q$) = 'ok', 'the first shop is refused under that rule');
reset role;
select t_assert((select amount from ledger_entries
  where order_id = 'fc245000-0000-4000-8000-00000000000b'
    and entry_type = 'adjustment' and note = 'refusal fee borne by the rider') = 2500,
  'the rider bears the 2500 fee');
-- the defect: this charged the customer another 2500, so the order paid 5000
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc240000-0000-4000-8000-000000000003"}', false);
select t_assert(t_o24($q$select order_part_outcome(
    (select id from order_parts where order_id = 'fc245000-0000-4000-8000-00000000000b'
       and vendor_id = 'fc241000-0000-4000-8000-00000000000b'),
    'refused', 'wrong_item')$q$) = 'ok', 'the second shop is refused too');
reset role;
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc245000-0000-4000-8000-00000000000b'
    and (entry_type = 'refusal_fee'
         or (entry_type = 'adjustment' and note = 'refusal fee borne by the rider'))) = 2500,
  'the order pays one 2500 fee: the rider bears it, and the customer is not charged a second one');
select t_assert(not exists (select 1 from ledger_entries
  where order_id = 'fc245000-0000-4000-8000-00000000000b' and entry_type = 'refusal_fee'),
  'no refusal_fee row at all: the customer bears none of it');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc245000-0000-4000-8000-00000000000b' and account_type = 'rider') = 500,
  -- 2500 fee he bears, less the 2000 trip he earned
  'and the rider''s own account on that order is the fee less the trip: 500');
delete from refusal_payer_rules where reason_code = 'damaged';
select t_assert(not exists (select 1 from refusal_payer_rules),
  'the map is empty again for whichever file runs next');
rollback;
