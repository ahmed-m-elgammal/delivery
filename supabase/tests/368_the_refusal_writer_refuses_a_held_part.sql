-- 0368: the refusal money writer refuses a held part, and its pickup arm runs.
--
-- Two things this file proves, both of them on the writer itself rather than
-- through order_part_outcome (0214), which already refuses a held part and
-- already holds a pickup to ready_for_pickup:
--
--   * a held part at the door raises outcome:part_held and writes no row - the
--     same refusal, with the same code, 0214 makes before it writes a decision.
--     Nothing clears a hold except 0025's two sync triggers, so a part that
--     ended with the flag still set is a part the vendor's own policy hides;
--     the writer must not be the door that lets one through. The second case
--     proves the guard is about the hold and not about the part: clear the call
--     and the same part writes its money.
--
--   * a pickup part is held to the counter. At ready_for_pickup it returns
--     quietly and writes nothing, which is 0213's agreed rule for pickup; before
--     the counter it raises outcome:wrong_step. Until 0368 the pickup branch of
--     0227's state check could not run at all, because the pickup early return
--     above it fired first - so 227's "a pickup part at the counter returns
--     quietly" passed whether that branch existed or not, and the two cases
--     below are what tells the two states apart.
--
-- Self-contained on the fc37 prefix, rolls back, creates no temp tables.
reset role;
begin;

insert into auth.users (id) values
  ('fc370000-0000-4000-8000-000000000002'),
  ('fc370000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fc370000-0000-4000-8000-000000000002', 'google', true, 'Customer 37', '01000037002', 'c37@test.example'),
  ('fc370000-0000-4000-8000-000000000003', 'google', true, 'Rider 37', '01000037003', 'r37@test.example');
insert into user_roles (user_id, role, status) values
  ('fc370000-0000-4000-8000-000000000003', 'rider', 'approved');
-- on shift, so 0314's release keeps the bag on him instead of putting it back
-- in the pool; case 4 is about the hold, not about dispatch
insert into riders (user_id, is_online) values
  ('fc370000-0000-4000-8000-000000000003', true);
insert into vendors (id, type_code, slug, name, status) values
  ('fc371000-0000-4000-8000-00000000000a', 'restaurant', 'rf37',
   '{"ar": "أ", "en": "Vendor 37"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fc372000-0000-4000-8000-00000000000a', 'fc371000-0000-4000-8000-00000000000a',
   '{"ar": "فرع", "en": "Branch"}', '{"ar": "شارع", "en": "Street"}', array['01000000009']);
insert into items (id, vendor_id, name, needs_preparation) values
  ('fc373000-0000-4000-8000-00000000000a', 'fc371000-0000-4000-8000-00000000000a',
   '{"en": "Platter"}', true);

-- one order, one part, at whatever state the case needs: 2500 fee at 20%, so the
-- commission is 500 and the trip is 2000. p_held puts the order on a
-- confirmation call nobody has made yet, which is what 0025 turns into is_held.
create or replace function t_case_37(p_order uuid, p_part uuid, p_status text,
                                     p_rider uuid, p_fulfilment text default 'delivery',
                                     p_held boolean default false)
returns void language plpgsql as $f$
begin
  insert into orders (id, settings_snapshot, customer_id, items_total, delivery_fee_total,
                      total_payable, address_line, address_phone,
                      needs_confirmation_call, call_confirmed_at)
  values (p_order, '{"commission_pct":20}', 'fc370000-0000-4000-8000-000000000002',
          8000, 2500, 10500, 'Street 1', '01000037002',
          p_held, case when p_held then null else now() end);
  insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                           rider_id, commission_pct, status_code, fulfilment)
  values (p_part, p_order, 'fc371000-0000-4000-8000-00000000000a',
          'fc372000-0000-4000-8000-00000000000a',
          case when p_fulfilment = 'pickup' then 'pickup' else 'delivery_platform' end,
          8000, p_rider, 20, p_status, p_fulfilment);
  insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total)
  values (p_part, 'fc373000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 8000, 8000);
end $f$;

-- 1. a pickup part still at the counter's approach raises, and writes nothing.
--    This is the case 0227 could not reach: the pickup early return fired before
--    its state check, so the writer answered 'ok' for any pickup part anywhere.
select t_case_37('fc375000-0000-4000-8000-00000000000a', 'fc374000-0000-4000-8000-00000000000a',
                 'placed', null, 'pickup');
select t_assert(t_ms($q$select record_refusal_ledger('fc374000-0000-4000-8000-00000000000a')$q$)
  = 'outcome:wrong_step',
  'a pickup part that has not reached the counter raises 0214''s own code, so the pickup arm of the state check is reachable and not dead code');
select t_assert(not exists (select 1 from ledger_entries
  where order_id = 'fc375000-0000-4000-8000-00000000000a'),
  'and writes no row on the way to that refusal');

-- 2. the same pickup part at the counter returns quietly: 0213's agreed rule is
--    that a pickup refusal ledgers no money, and this now passes because the
--    pickup arm let it through, not because an earlier return never looked
select t_case_37('fc375000-0000-4000-8000-00000000000b', 'fc374000-0000-4000-8000-00000000000b',
                 'ready_for_pickup', null, 'pickup');
select t_assert(t_ms($q$select record_refusal_ledger('fc374000-0000-4000-8000-00000000000b')$q$)
  = 'ok', 'a pickup part at the counter returns quietly');
select t_assert(not exists (select 1 from ledger_entries
  where order_id = 'fc375000-0000-4000-8000-00000000000b'),
  'and writes no row, which is 0213''s agreed rule for pickup');

-- 3. a held part at the door raises before it writes anything, with 0214's code
select t_case_37('fc375000-0000-4000-8000-00000000000c', 'fc374000-0000-4000-8000-00000000000c',
                 'on_the_way', 'fc370000-0000-4000-8000-000000000003', 'delivery', true);
select t_assert((select is_held from order_parts
  where id = 'fc374000-0000-4000-8000-00000000000c'),
  'the fixture part is held, the way 0025 sets the flag');
select t_assert(t_ms($q$select record_refusal_ledger('fc374000-0000-4000-8000-00000000000c')$q$)
  = 'outcome:part_held', 'a held part at the door raises 0214''s own code');
select t_assert(not exists (select 1 from ledger_entries
  where order_id = 'fc375000-0000-4000-8000-00000000000c'),
  'and writes no row at all: not the 2500 fee, not the 500 commission, not the 8000 of food either way, not the 2000 trip');

-- 4. the guard is about the hold, not the part: the same state with the call made
--    writes the money 227 pins for a part at the door
select t_case_37('fc375000-0000-4000-8000-00000000000d', 'fc374000-0000-4000-8000-00000000000d',
                 'on_the_way', 'fc370000-0000-4000-8000-000000000003', 'delivery', true);
update orders set call_confirmed_at = now()
 where id = 'fc375000-0000-4000-8000-00000000000d';
select t_assert(not (select is_held from order_parts
  where id = 'fc374000-0000-4000-8000-00000000000d'),
  'confirming the call clears the flag through 0025''s trigger');
select t_assert(t_ms($q$select record_refusal_ledger('fc374000-0000-4000-8000-00000000000d')$q$)
  = 'ok', 'the same part writes its money once the hold is cleared');
select t_assert((select count(*) from ledger_entries
  where order_id = 'fc375000-0000-4000-8000-00000000000d') = 5,
  'five rows, the same set 227 pins for a part at the door');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where order_id = 'fc375000-0000-4000-8000-00000000000d' and account_type = 'customer') = 10500,
  'the customer is 10500 out: 2500 fee and 8000 food');
rollback;
