-- 0221: correcting the second refused part of a multi-part order.
--
-- 0213 charges the delivery fee, its commission and the rider's trip once per
-- ORDER, on whichever refused part ledgers first, while 0214 stamps
-- fee_piasters on every refused part whatever was charged. 0216 built its
-- corrected target from the part's own fee_piasters and subtracted only the rows
-- carrying that part's outcome_id, so on a second refused part "already charged"
-- read zero and the delta was the whole amount. Two consequences, both here:
--
--   1. with the fee payer left on the customer, the delta inserted a second
--      forward refusal_fee for the order and
--      ledger_entries_refusal_fee_once_per_order raised 23505. The correction
--      could not be made at all, and the dashboard showed a duplicate key
--      instead of a refusal it could read.
--   2. with the fee moved off the customer no refusal_fee was attempted, so it
--      succeeded, and the rider_earning delta posted another -v_earning on the
--      second part. ledger_entries_once_per_part keys on the part, and this is a
--      different part, so it landed: a second DEBIT to the rider (the earning is
--      written negative, 0213), silently, with the audit row describing a
--      correction of one part.
--
-- Every part in 213 sits in its own order, so the once-per-order suppression
-- never ran with two refused parts in one order. This is that order: two shops,
-- one rider, one fee. Rolls back; ids use fc22.
reset role;
begin;

insert into auth.users (id) values
  ('fc220000-0000-4000-8000-000000000001'),
  ('fc220000-0000-4000-8000-000000000002'),
  ('fc220000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fc220000-0000-4000-8000-000000000001', 'google', true, 'Admin 22', '01000022001', 'a22@test.example'),
  ('fc220000-0000-4000-8000-000000000002', 'google', true, 'Customer 22', '01000022002', 'c22@test.example'),
  ('fc220000-0000-4000-8000-000000000003', 'google', true, 'Rider 22', '01000022003', 'r22@test.example');
insert into user_roles (user_id, role, status) values
  ('fc220000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fc220000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id) values ('fc220000-0000-4000-8000-000000000003');
insert into vendors (id, type_code, slug, name, status) values
  ('fc221000-0000-4000-8000-00000000000a', 'restaurant', 'rf22a',
   '{"ar": "أ", "en": "Vendor 22a"}', 'active'),
  ('fc221000-0000-4000-8000-00000000000b', 'restaurant', 'rf22b',
   '{"ar": "ب", "en": "Vendor 22b"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fc222000-0000-4000-8000-00000000000a', 'fc221000-0000-4000-8000-00000000000a',
   '{"ar": "فرع", "en": "Branch A"}', '{"ar": "شارع", "en": "Street"}', array['01000000001']),
  ('fc222000-0000-4000-8000-00000000000b', 'fc221000-0000-4000-8000-00000000000b',
   '{"ar": "فرع", "en": "Branch B"}', '{"ar": "شارع", "en": "Street"}', array['01000000002']);
insert into items (id, vendor_id, name, needs_preparation) values
  ('fc223000-0000-4000-8000-00000000000a', 'fc221000-0000-4000-8000-00000000000a',
   '{"en": "Platter"}', true),
  ('fc223000-0000-4000-8000-00000000000b', 'fc221000-0000-4000-8000-00000000000a',
   '{"en": "Can"}', false),
  ('fc223000-0000-4000-8000-00000000000c', 'fc221000-0000-4000-8000-00000000000b',
   '{"en": "Platter"}', true),
  ('fc223000-0000-4000-8000-00000000000d', 'fc221000-0000-4000-8000-00000000000b',
   '{"en": "Can"}', false);

create or replace function t_o22(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_o22(text) to authenticated;

-- one order, two shops, one rider, one delivery fee: 2500 at 20% commission, so
-- the trip is 2000 to the rider (0213 writes it negative)
insert into orders (id, settings_snapshot, customer_id, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone)
values ('fc225000-0000-4000-8000-00000000000a', '{"commission_pct":20}',
        'fc220000-0000-4000-8000-000000000002', 18000, 2500, 20500, 'Street 1', '01000022002');

create or replace function t_part_22(p_part uuid, p_vendor uuid, p_branch uuid,
                                     p_platter uuid, p_can uuid)
returns void language plpgsql as $f$
begin
  insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                           rider_id, commission_pct, status_code)
  values (p_part, 'fc225000-0000-4000-8000-00000000000a', p_vendor, p_branch,
          'delivery_platform', 9000, 'fc220000-0000-4000-8000-000000000003', 20,
          'on_the_way');
  insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total) values
    (p_part, p_platter, '{"en": "Platter"}', 1, 8000, 8000),
    (p_part, p_can, '{"en": "Can"}', 1, 1000, 1000);
end $f$;

select t_part_22('fc224000-0000-4000-8000-00000000000a', 'fc221000-0000-4000-8000-00000000000a',
  'fc222000-0000-4000-8000-00000000000a', 'fc223000-0000-4000-8000-00000000000a',
  'fc223000-0000-4000-8000-00000000000b');
select t_part_22('fc224000-0000-4000-8000-00000000000b', 'fc221000-0000-4000-8000-00000000000b',
  'fc222000-0000-4000-8000-00000000000b', 'fc223000-0000-4000-8000-00000000000c',
  'fc223000-0000-4000-8000-00000000000d');

-- 1. both parts refused by the rider, and the forward path charges the order once
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc220000-0000-4000-8000-000000000003"}', false);
select t_assert(t_o22($q$select order_part_outcome('fc224000-0000-4000-8000-00000000000a', 'refused', 'wrong_item')$q$)
  = 'ok', 'the rider refuses the first shop');
select t_assert(t_o22($q$select order_part_outcome('fc224000-0000-4000-8000-00000000000b', 'refused', 'wrong_item')$q$)
  = 'ok', 'and the second shop of the same order');
reset role;
select t_assert((select count(*) from ledger_entries
  where order_id = 'fc225000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_fee') = 1,
  'the order carries one delivery fee, charged on the part that ledgered first');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc225000-0000-4000-8000-00000000000a'
    and entry_type = 'rider_earning') = -2000,
  'and the rider earns the trip once: -2000, the sign 0213 writes');
select t_assert((select count(*) from ledger_entries
  where outcome_id = (select id from part_outcomes
                       where part_id = 'fc224000-0000-4000-8000-00000000000b')) = 2,
  'the second part posts its own food and nothing else');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc225000-0000-4000-8000-00000000000a'
    and account_type = 'rider') = -2000,
  'the rider''s total on the order is the one trip');

-- the guard the fix must not weaken: a second forward fee on the order, and a
-- second forward food-due row on a part, are still refused by 0218's indexes
do $$
begin
  begin
    insert into ledger_entries (account_type, account_id, order_id, entry_type, amount)
    values ('customer', 'fc220000-0000-4000-8000-000000000002',
            'fc225000-0000-4000-8000-00000000000a', 'refusal_fee', 100);
    raise exception 'TEST FAILED: a second forward refusal fee was accepted';
  exception when unique_violation then null;
  end;
  begin
    insert into ledger_entries (account_type, account_id, order_id, part_id,
                                entry_type, amount)
    values ('customer', 'fc220000-0000-4000-8000-000000000002',
            'fc225000-0000-4000-8000-00000000000a',
            'fc224000-0000-4000-8000-00000000000b', 'refusal_food_due', 100);
    raise exception 'TEST FAILED: a second forward food due was accepted';
  exception when unique_violation then null;
  end;
end $$;

-- 2. the reason corrected, the payer left alone: it must be possible at all
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc220000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o22($q$select admin_change_outcome('fc224000-0000-4000-8000-00000000000b', 'wrong_address')$q$)
  = 'ok', 'the second part''s reason can be corrected with the payer unchanged');
reset role;
select t_assert((select count(*) from ledger_entries
  where order_id = 'fc225000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_fee' and reverses_entry_id is null) = 1,
  'the order still carries exactly one forward fee');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc225000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_fee') = 2500,
  'and it is still the 2500 the first part charged, not 5000');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc225000-0000-4000-8000-00000000000a'
    and account_type = 'rider') = -2000,
  'the rider''s total did not move');
select t_assert((select count(*) from ledger_entries
  where outcome_id = (select id from part_outcomes
                       where part_id = 'fc224000-0000-4000-8000-00000000000b')
    and note = 'refusal correction delta') = 0,
  'nothing on this part moved, so the correction posted no row');
select t_assert((select jsonb_array_length(diff -> 'money_moved') from audit_log
  where action = 'admin_change_outcome' order by id desc limit 1) = 0,
  'and the audit row says so');

-- 3. the fee moved off the customer on the second part: it must not take the
-- rider's trip a second time
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc220000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o22($q$select admin_change_outcome('fc224000-0000-4000-8000-00000000000b', 'wrong_address', 'platform', 'customer')$q$)
  = 'ok', 'the second part''s fee can be moved off the customer');
reset role;
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc225000-0000-4000-8000-00000000000a'
    and account_type = 'rider') = -2000,
  'the rider''s total is exactly where the forward path put it: no second debit');
select t_assert(not exists (select 1 from ledger_entries
  where outcome_id = (select id from part_outcomes
                       where part_id = 'fc224000-0000-4000-8000-00000000000b')
    and entry_type = 'rider_earning'),
  'this part never held the trip, so the correction posted no earning against it');
select t_assert((select outcome_id from ledger_entries
  where order_id = 'fc225000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_fee' and reverses_entry_id is null)
  = (select id from part_outcomes where part_id = 'fc224000-0000-4000-8000-00000000000a'),
  'the fee stays on the decision that posted it, not on the part being corrected');
select t_assert((select diff -> 'order_lines_not_posted' from audit_log
  where action = 'admin_change_outcome' order by id desc limit 1)
  @> '["delivery_fee","rider_earning"]'::jsonb,
  'the audit row names the order lines this part never held');

-- 4. the part's own food still corrects: the gate is on the order-level lines only
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc220000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o22($q$select admin_change_outcome('fc224000-0000-4000-8000-00000000000b', 'damaged', null, 'platform')$q$)
  = 'ok', 'the food on the second part can still be moved to the platform');
reset role;
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fc224000-0000-4000-8000-00000000000b'
    and account_type = 'customer' and entry_type = 'refusal_food_due') = 0,
  'the customer owes nothing for that part''s food');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fc224000-0000-4000-8000-00000000000b'
    and account_type = 'platform' and entry_type = 'refusal_food_due') = -8000,
  'the platform books the cost, negative as 0213 writes it');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fc224000-0000-4000-8000-00000000000b'
    and account_type = 'vendor' and entry_type = 'refusal_food_due') = 8000,
  'the vendor is still paid in full for it');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc225000-0000-4000-8000-00000000000a'
    and account_type = 'rider') = -2000,
  'and the rider''s trip is still untouched');

-- 5. the part that did post the fee can still move it
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc220000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o22($q$select admin_change_outcome('fc224000-0000-4000-8000-00000000000a', 'damaged', 'platform', 'platform')$q$)
  = 'ok', 'the part that posted the fee can still move it to the platform');
reset role;
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc225000-0000-4000-8000-00000000000a'
    and account_type = 'customer' and entry_type = 'refusal_fee') = 0,
  'the fee is off the customer');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc225000-0000-4000-8000-00000000000a'
    and account_type = 'platform' and entry_type = 'platform_fee') = 0,
  'and its commission with it');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc225000-0000-4000-8000-00000000000a'
    and account_type = 'rider') = -2000,
  'the rider still holds the one trip he earned');

-- 6. the food put on the rider on the second part: he bears that food, and not
-- the order's fee with it. The fee is the line the second part never posted, and
-- the rider's account is where a delta would have charged it to him.
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fc220000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o22($q$select admin_change_outcome('fc224000-0000-4000-8000-00000000000b', 'damaged', null, 'rider')$q$)
  = 'ok', 'the food on the second part can be put on the rider');
reset role;
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fc224000-0000-4000-8000-00000000000b'
    and account_type = 'rider' and entry_type = 'adjustment') = 8000,
  'the rider bears that part''s food, 8000, and not the order''s fee on top of it');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc225000-0000-4000-8000-00000000000a'
    and account_type = 'rider') = 6000,
  'his total is the trip he earned plus the food he bears: -2000 + 8000');
select t_assert(not exists (select 1 from ledger_entries
  where outcome_id = (select id from part_outcomes
                       where part_id = 'fc224000-0000-4000-8000-00000000000b')
    and entry_type in ('refusal_fee', 'platform_fee', 'rider_earning')),
  'this part still posts no order-level line, the fee included');
rollback;
