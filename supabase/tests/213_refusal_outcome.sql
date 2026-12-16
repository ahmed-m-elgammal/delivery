-- 0212-0218: one outcome function, and the money that follows it. The case that
-- started it: a customer refuses at the door, the rider's only move was swipe
-- delivered, which charged him cash for food nobody took (0188). Rolls back.
reset role;
begin;

insert into auth.users (id) values
  ('fa210000-0000-4000-8000-000000000001'),
  ('fa210000-0000-4000-8000-000000000002'),
  ('fa210000-0000-4000-8000-000000000003'),
  ('fa210000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fa210000-0000-4000-8000-000000000001', 'google', true, 'Admin 21', '01000021001', 'a21@test.example'),
  ('fa210000-0000-4000-8000-000000000002', 'google', true, 'Customer 21', '01000021002', 'c21@test.example'),
  ('fa210000-0000-4000-8000-000000000003', 'google', true, 'Rider 21', '01000021003', 'r21@test.example'),
  ('fa210000-0000-4000-8000-000000000004', 'google', true, 'Outsider 21', '01000021004', 'o21@test.example');
insert into user_roles (user_id, role, status) values
  ('fa210000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fa210000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id) values ('fa210000-0000-4000-8000-000000000003');
insert into vendors (id, type_code, slug, name, status) values
  ('fa211000-0000-4000-8000-00000000000a', 'restaurant', 'rf21', '{"ar": "أ", "en": "Vendor 21"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fa212000-0000-4000-8000-00000000000a', 'fa211000-0000-4000-8000-00000000000a',
   '{"ar": "فرع", "en": "Branch"}', '{"ar": "شارع", "en": "Street"}',
   array['01000000000']);
insert into items (id, vendor_id, name, needs_preparation) values
  ('fa213000-0000-4000-8000-00000000000a', 'fa211000-0000-4000-8000-00000000000a', '{"en": "Platter"}', true),
  ('fa213000-0000-4000-8000-00000000000b', 'fa211000-0000-4000-8000-00000000000a', '{"en": "Can"}', false);

create or replace function t_o21(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;

-- one part on its way: one non-returnable line and one that can go back
create or replace function t_part_21(p_part uuid, p_order uuid, p_status text)
returns void language plpgsql as $f$
begin
  insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total,
                      total_payable, address_line, address_phone)
  values ('{"commission_pct":20}', p_order, 'fa210000-0000-4000-8000-000000000002',
          9000, 2500, 11500, 'Street 1', '01000021002');
  insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                           rider_id, commission_pct)
  values (p_part, p_order, 'fa211000-0000-4000-8000-00000000000a',
          'fa212000-0000-4000-8000-00000000000a', 'delivery_platform', 9000,
          'fa210000-0000-4000-8000-000000000003', 20);
  insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total) values
    (p_part, 'fa213000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 8000, 8000),
    (p_part, 'fa213000-0000-4000-8000-00000000000b', '{"en": "Can"}', 1, 1000, 1000);
  update order_parts set status_code = p_status where id = p_part;
end $f$;

select t_part_21('fa214000-0000-4000-8000-00000000000a', 'fa215000-0000-4000-8000-00000000000a', 'on_the_way');
select t_part_21('fa214000-0000-4000-8000-00000000000b', 'fa215000-0000-4000-8000-00000000000b', 'ready');
select t_part_21('fa214000-0000-4000-8000-00000000000c', 'fa215000-0000-4000-8000-00000000000c', 'on_the_way');
select t_part_21('fa214000-0000-4000-8000-00000000000d', 'fa215000-0000-4000-8000-00000000000d', 'on_the_way');
-- theft needs a part that already ended in a normal step: created delivered,
-- since moving it there writes the cash the block reverses.
select t_part_21('fa214000-0000-4000-8000-00000000000e', 'fa215000-0000-4000-8000-00000000000e', 'delivered');
select t_part_21('fa214000-0000-4000-8000-00000000000f', 'fa215000-0000-4000-8000-00000000000f', 'delivered');
select t_part_21('fa214000-0000-4000-8000-000000000010', 'fa215000-0000-4000-8000-000000000010', 'cancelled');
-- a held part: needs_confirmation_call holds it (0025)
update orders set needs_confirmation_call = true where id = 'fa215000-0000-4000-8000-00000000000f';
update order_parts set is_held = true where id = 'fa214000-0000-4000-8000-00000000000f';

grant execute on function t_o21(text) to authenticated;

-- 1. the rider records it, and the money follows the item rule
select t_assert(rider_has_active_part('fa210000-0000-4000-8000-000000000003'),
  'the part is unfinished before the refusal');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000003"}', false);
select t_assert(t_o21($q$select order_part_outcome('fa214000-0000-4000-8000-00000000000a', 'refused', 'wrong_item')$q$)
  = 'ok', 'the rider records the refusal');
select t_assert(t_o21($q$select order_part_outcome('fa214000-0000-4000-8000-00000000000a', 'refused', 'damaged')$q$)
  = 'outcome:already_recorded', 'a second outcome on the same part is refused');
reset role;

select t_assert((select status_code from order_parts
  where id = 'fa214000-0000-4000-8000-00000000000a') = 'refused', 'the part ends as refused');
select t_assert((select derived_status from orders
  where id = 'fa215000-0000-4000-8000-00000000000a') = 'cancelled', 'the order ends cancelled');
select t_assert((select status_code from order_parts
  where id = 'fa214000-0000-4000-8000-00000000000a') = 'refused',
  'the refused part is terminal, which is what lets him stop working on it');
select t_assert((select reason_code from refusals
  where part_id = 'fa214000-0000-4000-8000-00000000000a') = 'wrong_item',
  'the refusal row carries the reason code');
select t_assert((select count(*) from order_events
  where part_id = 'fa214000-0000-4000-8000-00000000000a' and status_code = 'refused'
    and actor_role = 'rider') = 1,
  'the rider writes the status event under his own role');
select t_assert((select food_piasters = 8000 and returnable_piasters = 1000
  from part_outcomes where part_id = 'fa214000-0000-4000-8000-00000000000a'),
  'the food is counted from the items standing, before they are stamped');
select t_assert((select count(*) from order_items
  where part_id = 'fa214000-0000-4000-8000-00000000000a' and cancelled_at is not null) = 2,
  'the items are stamped cancelled afterwards');
select t_assert((select amount from ledger_entries
  where order_id = 'fa215000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_fee') = 2500, 'the customer owes the fee');
select t_assert((select amount from ledger_entries
  where part_id = 'fa214000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_food_due' and account_type = 'customer') = 8000,
  'the customer owes the food that cannot go back');
select t_assert((select amount from ledger_entries
  where part_id = 'fa214000-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_food_due' and account_type = 'vendor') = 8000,
  'the vendor is paid in full');
select t_assert((select amount from ledger_entries
  where part_id = 'fa214000-0000-4000-8000-00000000000a'
    and entry_type = 'rider_earning') = -2000, 'the rider earns the trip');
select t_assert(not exists (select 1 from ledger_entries
  where part_id = 'fa214000-0000-4000-8000-00000000000a' and entry_type = 'cash_collected'),
  'the rider is not charged cash for food nobody took');
select t_assert((select array_agg(entry_type order by entry_type) from ledger_entries
  where outcome_id = (select id from part_outcomes
                       where part_id = 'fa214000-0000-4000-8000-00000000000a'))
  = array['platform_fee', 'refusal_fee', 'refusal_food_due', 'refusal_food_due',
          'rider_earning']::text[],
  'the decision wrote the fee, the commission, the food both ways and the earning');

-- 2. the state machine: the rider is at the door
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000003"}', false);
select t_assert(t_o21($q$select order_part_outcome('fa214000-0000-4000-8000-00000000000b', 'refused', 'wrong_item')$q$)
  = 'outcome:wrong_step', 'a part still on the counter cannot be refused');
select t_assert(t_o21($q$select order_part_outcome('fa214000-0000-4000-8000-00000000000f', 'refused', 'wrong_item')$q$)
  = 'outcome:part_held', 'a held part cannot be refused');
select t_assert(t_o21($q$select order_part_outcome('fa214000-0000-4000-8000-00000000000c', 'refused', 'theft')$q$)
  = 'outcome:reason_not_allowed', 'theft is not a rider''s reason to give');
reset role;

-- 3. who may act
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000004"}', false);
select t_assert(t_o21($q$select order_part_outcome('fa214000-0000-4000-8000-00000000000c', 'refused', 'damaged')$q$)
  = 'outcome:not_your_order', 'a stranger cannot refuse a part');
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o21($q$select order_part_outcome('fa214000-0000-4000-8000-00000000000c', 'theft', 'theft')$q$)
  = 'outcome:wrong_step', 'theft needs a part that ended normally');
reset role;

-- 4. the map is an exception over the item rule: the platform bears this one
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o21($q$select admin_set_refusal_payer('damaged', 'delivery_fee', 'any', 'platform')$q$)
  = 'ok', 'the admin moves the fee for one reason to the platform');
select t_assert(t_o21($q$select admin_set_refusal_payer('damaged', 'food', 'non_returnable', 'platform')$q$)
  = 'ok', 'and the food with it');
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000003"}', false);
select t_assert(t_o21($q$select order_part_outcome('fa214000-0000-4000-8000-00000000000c', 'refused', 'damaged')$q$)
  = 'ok', 'the rider refuses a damaged order under the new rule');
reset role;
select t_assert(not exists (select 1 from ledger_entries
  where order_id = 'fa215000-0000-4000-8000-00000000000c' and account_type = 'customer'),
  'the platform bears it, so the customer owes nothing');
select t_assert((select amount from ledger_entries
  where part_id = 'fa214000-0000-4000-8000-00000000000c'
    and entry_type = 'refusal_food_due' and account_type = 'vendor') = 8000,
  'the vendor is still paid for the food');
select t_assert((select amount from ledger_entries
  where part_id = 'fa214000-0000-4000-8000-00000000000c'
    and entry_type = 'rider_earning') = -2000, 'the rider still earns');

-- 5. the admin changes the decision: the delta per line and account (0216)
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o21($q$select admin_change_outcome('fa214000-0000-4000-8000-00000000000a', 'cold_or_not_as_described', 'platform', 'platform')$q$)
  = 'ok', 'the admin changes the reason and moves the cost to the platform');
reset role;
select t_assert((select reason_code from refusals
  where part_id = 'fa214000-0000-4000-8000-00000000000a') = 'cold_or_not_as_described',
  'the refusal row follows the new decision');
select t_assert((select count(*) from part_outcomes
  where part_id = 'fa214000-0000-4000-8000-00000000000a') = 1,
  'one decision row per part: the correction is in place, not a second row');
select t_assert((select diff ->> 'old_reason' from audit_log
  where action = 'admin_change_outcome') = 'wrong_item',
  'the audit row is where the old decision is still readable');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries where order_id = 'fa215000-0000-4000-8000-00000000000a'
    and account_type = 'customer' and entry_type = 'refusal_fee') = 0,
  'the fee the customer owed is off');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries where part_id = 'fa214000-0000-4000-8000-00000000000a'
    and account_type = 'customer' and entry_type = 'refusal_food_due') = 0,
  'and so is the food: -8000, not -16000');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries where part_id = 'fa214000-0000-4000-8000-00000000000a'
    and account_type = 'vendor' and entry_type = 'refusal_food_due') = 8000,
  'the vendor keeps its food: no delta on a line that did not move');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries where part_id = 'fa214000-0000-4000-8000-00000000000a'
    and entry_type = 'rider_earning') = -2000,
  'the earning did not change, so nothing was posted for it');
select t_assert((select count(*) from ledger_entries
  where part_id = 'fa214000-0000-4000-8000-00000000000a'
    and reverses_entry_id is not null) = 3,
  'three deltas: the fee, its commission and the food');
select t_assert((select jsonb_array_length(diff -> 'money_moved') from audit_log
  where action = 'admin_change_outcome') = 4,
  -- four: the customer''s food off, the platform''s on (a new line), the fee
  'the audit row carries the money that moved, the platform''s line included');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o21($q$select admin_change_outcome('fa214000-0000-4000-8000-00000000000c', 'damaged', 'platform', 'platform')$q$)
  = 'ok', 'the same decision, restated');
select t_assert(t_o21($q$select admin_change_outcome('fa214000-0000-4000-8000-00000000000c', 'damaged', 'platform', 'platform')$q$)
  = 'ok', 'and again');
select t_assert(t_o21($q$select admin_change_outcome('fa214000-0000-4000-8000-00000000000a', 'cold_or_not_as_described', 'rider', 'rider')$q$)
  = 'ok', 'the admin puts the cost on the rider');
reset role;
select t_assert((select count(*) from audit_log
  where action = 'admin_change_outcome'
    and jsonb_array_length(diff -> 'money_moved') = 0) = 2,
  'two corrections moved no money and posted no row, and say so');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries where part_id = 'fa214000-0000-4000-8000-00000000000a'
    and account_type = 'rider' and entry_type in ('adjustment', 'rider_earning')) = 10500,
  -- 2500 + 8000: the fee and the food. The earning is reversed by its own row,
  -- not added as a cost - counting it twice is what read 12500 while the ledger
  -- was right.
  'the rider now bears the fee and the food: 2500 + 8000');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries where part_id = 'fa214000-0000-4000-8000-00000000000a'
    and account_type = 'vendor') = 8000,
  'and the vendor is still paid its food');

-- 6. the waiver: a charged customer is not locked out for ever
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where account_type = 'customer' and account_id = 'fa210000-0000-4000-8000-000000000002') = 0,
  'this customer owes nothing after the override');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o21($q$select admin_waive_customer('fa210000-0000-4000-8000-000000000002', 100)$q$)
  = 'money:exceeds_balance', 'a waiver cannot exceed what is owed');
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000003"}', false);
select t_assert(t_o21($q$select order_part_outcome('fa214000-0000-4000-8000-00000000000d', 'refused', 'late_past_promise')$q$)
  = 'ok', 'a fourth order is refused, and charges the customer');
reset role;
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where account_type = 'customer' and account_id = 'fa210000-0000-4000-8000-000000000002') = 10500,
  'the customer owes the fee and the food');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o21($q$select admin_waive_customer('fa210000-0000-4000-8000-000000000002', 10500, 'goodwill')$q$)
  = 'ok', 'the admin waives the whole balance');
reset role;
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where account_type = 'customer' and account_id = 'fa210000-0000-4000-8000-000000000002') = 0,
  'the customer can order again');

-- 7. theft: money only, on an ended part
insert into ledger_entries (account_type, account_id, order_id, part_id, entry_type, amount)
values ('rider', 'fa210000-0000-4000-8000-000000000003',
        'fa215000-0000-4000-8000-00000000000e', 'fa214000-0000-4000-8000-00000000000e',
        'cash_collected', 11500);
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000003"}', false);
select t_assert(t_o21($q$select order_part_outcome('fa214000-0000-4000-8000-00000000000e', 'theft', 'theft')$q$)
  = 'outcome:reason_not_allowed', 'a rider cannot record his own theft');
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o21($q$select order_part_outcome('fa214000-0000-4000-8000-00000000000e', 'theft', 'theft')$q$)
  = 'ok', 'the admin records the theft');
reset role;
select t_assert((select status_code from order_parts
  where id = 'fa214000-0000-4000-8000-00000000000e') = 'delivered',
  'theft writes no status event');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fa214000-0000-4000-8000-00000000000e'
    and entry_type = 'cash_collected') = 0, 'the cash he never collected is reversed');
select t_assert((select amount from ledger_entries
  where part_id = 'fa214000-0000-4000-8000-00000000000e'
    and entry_type = 'adjustment') = 9000, 'the rider pays for the food he took');

-- 8. the vendor sees it: the code and the payout
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000001"}', false);
insert into user_roles (user_id, role, status) values
  ('fa210000-0000-4000-8000-000000000004', 'vendor_staff', 'approved');
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fa211000-0000-4000-8000-00000000000a', 'fa210000-0000-4000-8000-000000000004', 'owner');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa210000-0000-4000-8000-000000000004"}', false);
select t_assert((select count(*) from jsonb_array_elements(
    vendor_board('fa212000-0000-4000-8000-00000000000a') -> 'refused')) >= 1,
  'the vendor board carries the refused parts');
select t_assert((select bool_and(r ->> 'reason' is not null
                          and (r ->> 'vendor_paid')::boolean)
  from jsonb_array_elements(
    vendor_board('fa212000-0000-4000-8000-00000000000a') -> 'refused') r),
  'each refused row names its reason code and whether the vendor is paid');
select t_assert(not exists (select 1 from jsonb_array_elements(
    vendor_board('fa212000-0000-4000-8000-00000000000a') -> 'orders') c
  where (c ->> 'status') = 'refused'),
  'a refused part is not on the live board');
-- 10. a delta may sit beside the row it adjusts, but a second forward charge
-- still cannot land (0218). As the owner: as the vendor session above it, the
-- insert stops at RLS, not at the unique_violation this block wants.
reset role;
do $$
begin
  begin
    insert into ledger_entries (account_type, account_id, order_id, entry_type, amount)
    values ('customer', 'fa210000-0000-4000-8000-000000000002',
            'fa215000-0000-4000-8000-00000000000d', 'refusal_fee', 100);
    raise exception 'TEST FAILED: a second forward refusal fee was accepted';
  exception when unique_violation then null;
  end;
  begin
    insert into ledger_entries (account_type, account_id, order_id, part_id,
                                entry_type, amount)
    values ('customer', 'fa210000-0000-4000-8000-000000000002',
            'fa215000-0000-4000-8000-00000000000d',
            'fa214000-0000-4000-8000-00000000000d', 'refusal_food_due', 100);
    raise exception 'TEST FAILED: a second forward food due was accepted';
  exception when unique_violation then null;
  end;
end $$;
select t_assert((select count(*) from ledger_entries
  where order_id = 'fa215000-0000-4000-8000-00000000000d'
    and entry_type = 'refusal_fee' and reverses_entry_id is null) = 1,
  'one forward fee on the order, and the guard that says so still holds');

-- 9. the retired trigger stays retired: a bare refusals row writes no money. The
-- reachable case: a part at 'cancelled' has no ledger rows, so it passed the
-- guard and used to be charged as a customer refusal.
insert into refusals (part_id, customer_id) values
  ('fa214000-0000-4000-8000-000000000010', 'fa210000-0000-4000-8000-000000000002'),
  ('fa214000-0000-4000-8000-00000000000f', 'fa210000-0000-4000-8000-000000000002');
select t_assert(not exists (select 1 from ledger_entries
  where part_id in ('fa214000-0000-4000-8000-000000000010',
                    'fa214000-0000-4000-8000-00000000000f')),
  'a bare refusals row writes no ledger rows, cancelled or delivered');
select t_assert((select count(*) from refusals
  where part_id in ('fa214000-0000-4000-8000-000000000010',
                    'fa214000-0000-4000-8000-00000000000f')) = 2,
  'the rows themselves are still just rows');

-- 10. clear the map this file wrote: every file runs in one transaction, so a
-- rule left behind trips the next file's "the map ships empty".
reset role;
delete from refusal_payer_rules
 where reason_code = 'damaged'
   and ((cost_line = 'delivery_fee' and item_class = 'any')
        or (cost_line = 'food' and item_class = 'non_returnable'));
select t_assert(not exists (select 1 from refusal_payer_rules),
  'the map is empty again for whichever file runs next');
rollback;
