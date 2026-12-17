-- 0215: the admin's refusals reads and writes, called for real.
--
-- Two reasons this file exists. Nothing in the repo called admin_refusals_list,
-- so a base CTE that selected the order's customer twice reached the branch and
-- only broke on the first call. And nothing anywhere inserted a
-- refusal_payer_rules row, so "who pays comes from a map" was untested - the
-- precedence in refusal_payer_for is exactly the kind of ordering that inverts
-- silently in a later edit.
--
-- Fixture note: the outcome row below is stamped payer platform/platform, so
-- 0213's trigger charges the CUSTOMER nothing - it still pays the vendor in full
-- and writes the platform's own refusal_food_due row, which is the point of the
-- map test in section 5. The waiver is therefore tested against a balance this
-- file creates by hand: a debt is a POSITIVE customer balance, which is what
-- place_order reads (0035:96-100). Rolls back; ids use fb21.
reset role;
begin;

insert into auth.users (id) values
  ('fb210000-0000-4000-8000-000000000001'),
  ('fb210000-0000-4000-8000-000000000002'),
  ('fb210000-0000-4000-8000-000000000003'),
  ('fb210000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fb210000-0000-4000-8000-000000000001', 'google', true, 'Admin 21', '01000021501', 'a21@test.example'),
  ('fb210000-0000-4000-8000-000000000002', 'google', true, 'Customer 21', '01000021502', 'c21@test.example'),
  ('fb210000-0000-4000-8000-000000000003', 'google', true, 'Rider 21', '01000021503', 'r21@test.example'),
  ('fb210000-0000-4000-8000-000000000004', 'google', true, 'Stranger 21', '01000021504', 's21@test.example');
insert into user_roles (user_id, role, status) values
  ('fb210000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fb210000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id) values ('fb210000-0000-4000-8000-000000000003');
insert into vendors (id, type_code, slug, name, status) values
  ('fb211000-0000-4000-8000-00000000000a', 'restaurant', 'rf215',
   '{"ar": "أ", "en": "Vendor 21"}', 'active');
insert into items (id, vendor_id, name, needs_preparation) values
  ('fb213000-0000-4000-8000-00000000000a', 'fb211000-0000-4000-8000-00000000000a',
   '{"en": "Platter"}', true);

-- order A: one part still at placed, with a decision on it, for the list
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone)
values ('{"commission_pct":20}', 'fb215000-0000-4000-8000-00000000000a',
        'fb210000-0000-4000-8000-000000000002', 9000, 2500, 11500, 'Street 1', '01000021502');
insert into order_parts (id, order_id, vendor_id, flow_code, status_code, items_total, commission_pct)
values ('fb214000-0000-4000-8000-00000000000a', 'fb215000-0000-4000-8000-00000000000a',
        'fb211000-0000-4000-8000-00000000000a', 'delivery_platform', 'placed', 9000, 20);
insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total)
values ('fb214000-0000-4000-8000-00000000000a',
        'fb213000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 8000, 8000);
-- the part's status and the order's derived status come through the real path:
-- an order_events row, which 0026's trigger applies to both
insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
values ('fb215000-0000-4000-8000-00000000000a', 'fb214000-0000-4000-8000-00000000000a',
        'accepted', 'fb210000-0000-4000-8000-000000000001', 'vendor_staff');
-- 0227: the decision's money hook now checks the part is at the door, so the
-- fixture puts it there; from_status below records where the row says it was.
update order_parts set status_code = 'on_the_way'
 where id = 'fb214000-0000-4000-8000-00000000000a';
insert into part_outcomes (id, part_id, order_id, outcome, reason_code, actor_id,
                           actor_role, from_status, fee_piasters, food_piasters,
                           payer_fee, payer_food)
values ('fb216000-0000-4000-8000-00000000000a', 'fb214000-0000-4000-8000-00000000000a',
        'fb215000-0000-4000-8000-00000000000a', 'refused', 'wrong_item',
        'fb210000-0000-4000-8000-000000000001', 'admin', 'placed',
        2500, 8000, 'platform', 'platform');

-- order B: a part with its rider at the door, so a refusal through 0214 can run
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone)
values ('{"commission_pct":20}', 'fb215000-0000-4000-8000-00000000000b',
        'fb210000-0000-4000-8000-000000000002', 9000, 2500, 11500, 'Street 1', '01000021502');
insert into order_parts (id, order_id, vendor_id, flow_code, status_code, items_total,
                         rider_id, commission_pct)
values ('fb214000-0000-4000-8000-00000000000b', 'fb215000-0000-4000-8000-00000000000b',
        'fb211000-0000-4000-8000-00000000000a', 'delivery_platform', 'on_the_way', 9000,
        'fb210000-0000-4000-8000-000000000003', 20);
insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total)
values ('fb214000-0000-4000-8000-00000000000b',
        'fb213000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 8000, 8000);

create or replace function t_o215(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;

grant execute on function t_o215(text) to authenticated;

-- the expected code comes from the server's own function, and it is read before
-- the role switch: order_code is not executable by authenticated, and a literal
-- here would stop testing the server's rule
-- a custom setting needs a dot in its name, or Postgres rejects it as an
-- unrecognized configuration parameter
select set_config('t215.order_code', order_code('fb215000-0000-4000-8000-00000000000a'), false);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb210000-0000-4000-8000-000000000001"}', false);

-- 1. the list: one call, read once, every field asserted off that snapshot
do $$
declare v jsonb := admin_refusals_list(null, null);
        r jsonb;
begin
  -- scoped to this file's order: 213 leaves its own decisions behind when the
  -- suite runs in one transaction, and a global count would be a different
  -- number depending on who ran first
  perform t_assert((select count(*) from jsonb_array_elements(v -> 'rows') x
                    where x ->> 'order_id' = 'fb215000-0000-4000-8000-00000000000a') = 1,
    'the list returns this order''s decision and does not raise an ambiguous column reference');
  select x into r from jsonb_array_elements(v -> 'rows') x
   where x ->> 'order_id' = 'fb215000-0000-4000-8000-00000000000a';
  perform t_assert((r ->> 'customer_id')::uuid = 'fb210000-0000-4000-8000-000000000002',
    'each row carries the customer the waiver is posted against');
  perform t_assert(r ->> 'reason' = 'wrong_item', 'the row carries the reason code, not free text');
  perform t_assert(r ->> 'derived_status' = 'accepted',
    'the row carries the order summary, and it is the value the event set');
  perform t_assert(r ->> 'order_code' = current_setting('t215.order_code'),
    'the row carries the order code the server''s own function gives');
end $$;

-- 2. the policy the record panel's dropdowns are built from
do $$
declare v jsonb := admin_refusal_policy();
begin
  perform t_assert(jsonb_array_length(v -> 'rules') = 0, 'the map ships empty');
  perform t_assert(v -> 'default' ->> 'food_returnable' = 'none',
    'and the spec says returnable food costs nobody');
  perform t_assert(jsonb_array_length(v -> 'reasons') >= 10,
    'every reason code is offered, so the panel has something to pick');
  perform t_assert(jsonb_array_length(v -> 'payers') = 4, 'and the four accounts a cost can land on');
end $$;

-- 3. one write moves one cost line, and it is audited
select t_assert(jsonb_array_length(
    admin_set_refusal_payer(null, 'food', 'returnable', 'platform') -> 'rules') = 1,
  'one wildcard row is an exception the screen can read back');
select t_assert(exists (select 1 from audit_log
  where action = 'admin_set_refusal_payer' and diff ->> 'payer' = 'platform'),
  'and the write is audited with the payer it set');
select t_assert(jsonb_array_length(
    admin_set_refusal_payer(null, 'food', 'returnable', null) -> 'rules') = 0,
  'clearing the row puts the spec back');

-- 4. the precedence: exact reason before any-reason, exact item class before any
reset role;
insert into refusal_payer_rules (reason_code, cost_line, item_class, payer) values
  (null, 'food', 'any', 'vendor'),
  ('wrong_item', 'food', 'any', 'rider'),
  ('wrong_item', 'food', 'non_returnable', 'platform');
select t_assert(refusal_payer_for('wrong_item', 'food', 'non_returnable') = 'platform',
  'the exact reason and the exact item class win');
select t_assert(refusal_payer_for('wrong_item', 'food', 'returnable') = 'rider',
  'a reason with no exact class falls to its any-class row, not to the any-reason row');
select t_assert(refusal_payer_for('damaged', 'food', 'returnable') = 'vendor',
  'a reason with no row at all falls to the any-reason row');
select t_assert(refusal_payer_for('damaged', 'delivery_fee', 'any') is null,
  'and a triple with no row anywhere answers null, so the item rule applies');
-- only this file's three rows: another file's rules are not this file's to clear
delete from refusal_payer_rules
 where (reason_code is null and cost_line = 'food' and item_class = 'any' and payer = 'vendor')
    or (reason_code = 'wrong_item' and cost_line = 'food' and item_class = 'any' and payer = 'rider')
    or (reason_code = 'wrong_item' and cost_line = 'food' and item_class = 'non_returnable'
        and payer = 'platform');

-- 5. a rule row moves the money off the customer. The fee gets a rule too, so
-- the customer is charged nothing at all by this order and section 7's balance
-- is exactly the row it inserts itself.
insert into refusal_payer_rules (reason_code, cost_line, item_class, payer) values
  ('wrong_item', 'food', 'non_returnable', 'platform'),
  ('wrong_item', 'delivery_fee', 'any', 'platform');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb210000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o215($q$select order_part_outcome('fb214000-0000-4000-8000-00000000000b', 'refused', 'wrong_item')$q$)
  = 'ok', 'the admin records the refusal on the part whose rider is at the door');
reset role;
select t_assert(not exists (select 1 from ledger_entries
  where part_id = 'fb214000-0000-4000-8000-00000000000b'
    and account_type = 'customer' and entry_type = 'refusal_food_due'),
  'the map moved the food: the customer is not charged for it');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fb214000-0000-4000-8000-00000000000b'
    and account_type = 'platform' and entry_type = 'refusal_food_due') = -8000,
  'and the platform bears it instead, as a cost: negative on the platform account');
select t_assert(exists (select 1 from ledger_entries
  where part_id = 'fb214000-0000-4000-8000-00000000000b' and outcome_id is not null),
  'every row the writer posts names the decision that wrote it');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fb215000-0000-4000-8000-00000000000b' and account_type = 'customer') = 0,
  'and the customer owes nothing on the refused order: both cost lines moved');
delete from refusal_payer_rules
 where reason_code = 'wrong_item' and cost_line in ('food', 'delivery_fee')
   and payer = 'platform';

-- 5b. what a real single-part refusal does to the order's summary: the part is
-- refused, so the only part is terminal and the order reads cancelled. This is
-- the state the app actually reaches, unlike the fixture's order A.
select t_assert((select derived_status from orders
  where id = 'fb215000-0000-4000-8000-00000000000b') = 'cancelled',
  'a single-part refusal leaves the order cancelled, through the real path');

-- 6. the customer reads their own decision, and only their own
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb210000-0000-4000-8000-000000000002"}', false);
select t_assert((select count(*) from part_outcomes
  where part_id = 'fb214000-0000-4000-8000-00000000000a') = 1,
  'the customer reads the decision on their own order, which the tracking card needs');
select set_config('request.jwt.claims', '{"sub":"fb210000-0000-4000-8000-000000000004"}', false);
select t_assert((select count(*) from part_outcomes) = 0,
  'and a stranger reads none of it');

-- 7. the waiver is capped at what is owed, and the balance is this file's own
reset role;
-- a debt is a positive customer balance, and 'adjustment' is outside the
-- forward-charge indexes (0218), so this row is this file's own and collides
-- with nothing the money hook writes
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount, note)
values ('customer', 'fb210000-0000-4000-8000-000000000002',
        'fb215000-0000-4000-8000-00000000000a', 'adjustment', 2500, 'owed');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where account_type = 'customer' and account_id = 'fb210000-0000-4000-8000-000000000002') = 2500,
  'the customer owes the fee, and nothing else in this fixture charged them');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb210000-0000-4000-8000-000000000001"}', false);
select t_assert(t_o215($q$select admin_waive_customer('fb210000-0000-4000-8000-000000000002', 2600)$q$)
  = 'money:exceeds_balance', 'a waiver cannot exceed the balance');
select t_assert(t_o215($q$select admin_waive_customer('fb210000-0000-4000-8000-000000000002', 2500)$q$)
  = 'ok', 'and it can clear it');
reset role;
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where account_type = 'customer' and account_id = 'fb210000-0000-4000-8000-000000000002') = 0,
  'the customer can order again');
rollback;
