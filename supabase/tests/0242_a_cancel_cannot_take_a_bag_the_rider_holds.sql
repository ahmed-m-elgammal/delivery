-- 0242: a cancel cannot take a bag a rider is already carrying.
--
-- What this file proves:
--   * the admin cancel is refused, and writes nothing at all, while a bag is at
--     picked_up or on_the_way - the state where the rider has the food and the
--     customer's cash is about to be in his hands;
--   * the customer cancel is refused in the multi-vendor case the two existing
--     checks let through: one shop has taken its order and a rider has it, the
--     other has not answered yet, so the whole-order cancel used to succeed and
--     take the rider's bag with it;
--   * a bag that is not past pickup is still cancellable, rider or no rider -
--     the guard is the pickup line, not the assignment, because no money has
--     been written at that point and the rider can hand the bag back himself
--     (0155);
--   * the single-vendor picked-up order still answers vendor_accepted, so this
--     file adds a case without changing the answer the app already knows;
--   * the refusal door is open on exactly the bag the cancel just refused, and
--     it pays the rider the trip, so the fee has somewhere to go rather than
--     having been destroyed;
--   * nothing the refused cancel touched moved: no status, no cancelled_at, no
--     event, no ledger row, no audit row.
--
-- Rolls back; the ids are used by no other test.

reset role;
begin;

insert into auth.users (id) values
  ('fb242000-0000-4000-8000-000000000001'),
  ('fb242000-0000-4000-8000-000000000002'),
  ('fb242000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fb242000-0000-4000-8000-000000000001', 'google', true, 'Admin 242', '01000024201', 'a242@test.example'),
  ('fb242000-0000-4000-8000-000000000002', 'google', true, 'Customer 242', '01000024202', 'c242@test.example'),
  ('fb242000-0000-4000-8000-000000000003', 'google', true, 'Rider 242', '01000024203', 'r242@test.example');
insert into user_roles (user_id, role, status) values
  ('fb242000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fb242000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id) values ('fb242000-0000-4000-8000-000000000003');
insert into vendors (id, type_code, slug, name, status) values
  ('fb242100-0000-4000-8000-00000000000a', 'restaurant', 't242', '{"ar": "أ", "en": "Vendor 242"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fb242200-0000-4000-8000-00000000000a', 'fb242100-0000-4000-8000-00000000000a',
   '{"ar": "فرع", "en": "Branch"}', '{"ar": "شارع", "en": "Street"}', array['01000000000']);
insert into items (id, vendor_id, name, needs_preparation) values
  ('fb242300-0000-4000-8000-00000000000a', 'fb242100-0000-4000-8000-00000000000a',
   '{"en": "Platter"}', true);

-- one order row, then one bag on it. The status is written straight to the
-- column, the way every refusal fixture does: order_parts has no writer that
-- needs an event here, and the money is what this file is about.
create or replace function t_order_242(p_order uuid) returns void
language sql as $f$
  insert into orders (id, settings_snapshot, customer_id, items_total, delivery_fee_total,
                      total_payable, address_line, address_phone)
  values (p_order, '{"commission_pct":20}', 'fb242000-0000-4000-8000-000000000002',
          9000, 2500, 11500, 'Street 1', '01000024202');
$f$;

create or replace function t_part_242(p_part uuid, p_order uuid, p_status text,
                                      p_rider uuid, p_accepted boolean default true)
returns void language plpgsql as $f$
begin
  insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                           rider_id, commission_pct, accepted_at, cancellable_until)
  values (p_part, p_order, 'fb242100-0000-4000-8000-00000000000a',
          'fb242200-0000-4000-8000-00000000000a', 'delivery_platform', 9000,
          p_rider, 20,
          case when p_accepted then now() - interval '1 minute' end,
          now() + interval '30 minutes');
  insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total)
  values (p_part, 'fb242300-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 9000, 9000);
  update order_parts set status_code = p_status where id = p_part;
end $f$;

grant execute on function t_order_242(uuid) to authenticated;
grant execute on function t_part_242(uuid, uuid, text, uuid, boolean) to authenticated;

-- A. the admin cancel, with the rider carrying the bag
select t_order_242('fb242400-0000-4000-8000-00000000000a');
select t_part_242('fb242500-0000-4000-8000-00000000000a', 'fb242400-0000-4000-8000-00000000000a',
                  'picked_up', 'fb242000-0000-4000-8000-000000000003');
select t_order_242('fb242400-0000-4000-8000-00000000000b');
select t_part_242('fb242500-0000-4000-8000-00000000000b', 'fb242400-0000-4000-8000-00000000000b',
                  'on_the_way', 'fb242000-0000-4000-8000-000000000003');

-- B. not past pickup: a bag on the counter with a rider already on it, and a
--    plain open bag nobody has touched
select t_order_242('fb242400-0000-4000-8000-00000000000c');
select t_part_242('fb242500-0000-4000-8000-00000000000c', 'fb242400-0000-4000-8000-00000000000c',
                  'ready', 'fb242000-0000-4000-8000-000000000003');
select t_order_242('fb242400-0000-4000-8000-00000000000d');
select t_part_242('fb242500-0000-4000-8000-00000000000d', 'fb242400-0000-4000-8000-00000000000d',
                  'placed', null, false);

-- C. the multi-vendor customer cancel: one bag carried, one shop silent
select t_order_242('fb242400-0000-4000-8000-00000000000e');
select t_part_242('fb242500-0000-4000-8000-00000000000e', 'fb242400-0000-4000-8000-00000000000e',
                  'on_the_way', 'fb242000-0000-4000-8000-000000000003');
select t_part_242('fb242500-0000-4000-8000-00000000000f', 'fb242400-0000-4000-8000-00000000000e',
                  'placed', null, false);

-- D. the same shape without the pickup: still the customer's to cancel
select t_order_242('fb242400-0000-4000-8000-000000000010');
select t_part_242('fb242500-0000-4000-8000-000000000010', 'fb242400-0000-4000-8000-000000000010',
                  'ready', 'fb242000-0000-4000-8000-000000000003');
select t_part_242('fb242500-0000-4000-8000-000000000011', 'fb242400-0000-4000-8000-000000000010',
                  'placed', null, false);

-- E. one vendor, picked up: the answer the app already knows
select t_order_242('fb242400-0000-4000-8000-000000000012');
select t_part_242('fb242500-0000-4000-8000-000000000012', 'fb242400-0000-4000-8000-000000000012',
                  'picked_up', 'fb242000-0000-4000-8000-000000000003');

-- ---------------------------------------------------------------------------
-- the admin door refuses a bag the rider is carrying, and writes nothing
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb242000-0000-4000-8000-000000000001');
select t_assert(t_ms($q$select admin_cancel_order('fb242400-0000-4000-8000-00000000000a')$q$)
  = 'admin_orders:past_pickup', 'a picked-up bag is not the admin''s to cancel');
select t_assert(t_ms($q$select admin_cancel_order('fb242400-0000-4000-8000-00000000000b')$q$)
  = 'admin_orders:past_pickup', 'nor is a bag on the way to the door');
reset role;

select t_assert((select status_code from order_parts
  where id = 'fb242500-0000-4000-8000-00000000000a') = 'picked_up',
  'the refused cancel left the bag where it was');
select t_assert((select cancelled_at from orders
  where id = 'fb242400-0000-4000-8000-00000000000a') is null,
  'and left the order open');
select t_assert(not exists (select 1 from order_events
  where order_id = 'fb242400-0000-4000-8000-00000000000a' and status_code = 'cancelled'),
  'no cancelled event was written');
select t_assert(not exists (select 1 from order_events
  where order_id = 'fb242400-0000-4000-8000-00000000000a'),
  'and no event of any kind, so the bag never moved');
select t_assert(not exists (select 1 from ledger_entries
  where order_id in ('fb242400-0000-4000-8000-00000000000a', 'fb242400-0000-4000-8000-00000000000b')),
  'the money is untouched, which is the point: nothing was lost and nothing was paid');
select t_assert(not exists (select 1 from audit_log
  where action = 'admin_cancel_order'
    and row_id in ('fb242400-0000-4000-8000-00000000000a', 'fb242400-0000-4000-8000-00000000000b')),
  'a refused cancel leaves no audit row behind it');

-- the door is not closed for everything: a bag on the counter still cancels
select t_as_authenticated('fb242000-0000-4000-8000-000000000001');
select t_assert(t_ms($q$select admin_cancel_order('fb242400-0000-4000-8000-00000000000c')$q$) = 'ok',
  'a ready bag a rider has not picked up is still cancellable');
select t_assert(t_ms($q$select admin_cancel_order('fb242400-0000-4000-8000-00000000000d')$q$) = 'ok',
  'and so is an ordinary open order');
reset role;

select t_assert((select status_code from order_parts
  where id = 'fb242500-0000-4000-8000-00000000000c') = 'cancelled',
  'the ready bag ended cancelled');
select t_assert((select cancelled_at from orders
  where id = 'fb242400-0000-4000-8000-00000000000c') is not null,
  'and its order with it');
select t_assert(not exists (select 1 from ledger_entries
  where order_id = 'fb242400-0000-4000-8000-00000000000c'),
  'a cancel at ready writes no money either way - no fee, no food, no trip');
select t_assert((select count(*) from audit_log
  where action = 'admin_cancel_order' and row_id = 'fb242400-0000-4000-8000-00000000000c') = 1,
  'the cancel that went through is on the trail');

-- ---------------------------------------------------------------------------
-- the customer door: the multi-vendor loophole, and the same order without it
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb242000-0000-4000-8000-000000000002');
select t_assert(t_ms($q$select cancel_order('fb242400-0000-4000-8000-00000000000e')$q$)
  = 'cancel_order:past_pickup',
  'the customer cannot cancel a whole order that a rider is already carrying');
reset role;

select t_assert((select status_code from order_parts
  where id = 'fb242500-0000-4000-8000-00000000000e') = 'on_the_way',
  'the carried bag survived the refused cancel');
select t_assert((select status_code from order_parts
  where id = 'fb242500-0000-4000-8000-00000000000f') = 'placed',
  'and so did the shop that had not answered');
select t_assert((select cancelled_at from orders
  where id = 'fb242400-0000-4000-8000-00000000000e') is null,
  'the order is still open');

select t_as_authenticated('fb242000-0000-4000-8000-000000000002');
select t_assert(t_ms($q$select cancel_order('fb242400-0000-4000-8000-000000000010')$q$) = 'ok',
  'with the bag still on the counter the customer keeps their window, rider or no rider');
reset role;

select t_assert((select status_code from order_parts
  where id = 'fb242500-0000-4000-8000-000000000010') = 'cancelled',
  'every bag of that order ended cancelled');
select t_assert((select status_code from order_parts
  where id = 'fb242500-0000-4000-8000-000000000011') = 'cancelled',
  'including the one nobody had touched');

-- the single-vendor picked-up order still answers what it always did
select t_as_authenticated('fb242000-0000-4000-8000-000000000002');
select t_assert(t_ms($q$select cancel_order('fb242400-0000-4000-8000-000000000012')$q$)
  = 'cancel_order:vendor_accepted',
  'one vendor, picked up: the same answer as before this migration');
reset role;

-- ---------------------------------------------------------------------------
-- the fee has somewhere to go: the refusal door is open on that exact bag
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb242000-0000-4000-8000-000000000003');
select t_assert(t_ms($q$select order_part_outcome(
    'fb242500-0000-4000-8000-00000000000a', 'refused', 'no_answer_at_the_door')$q$) = 'ok',
  'the rider records the refusal on the bag the cancel was refused for');
reset role;

select t_assert((select amount from ledger_entries
  where part_id = 'fb242500-0000-4000-8000-00000000000a' and entry_type = 'rider_earning') = -2000,
  'the rider is paid the trip: 2500 fee less 20 percent commission');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where account_type = 'rider' and account_id = 'fb242000-0000-4000-8000-000000000003') = -2000,
  'his balance says the platform owes him, not that he owes the cash for food nobody took');
select t_assert((select amount from ledger_entries
  where order_id = 'fb242400-0000-4000-8000-00000000000a' and entry_type = 'refusal_fee') = 2500,
  'the customer owes the fee once');
select t_assert((select amount from ledger_entries
  where part_id = 'fb242500-0000-4000-8000-00000000000a'
    and entry_type = 'refusal_food_due' and account_type = 'vendor') = 9000,
  'and the shop is paid in full for food that cannot go back');
select t_assert((select count(*) from ledger_entries
  where order_id = 'fb242400-0000-4000-8000-00000000000a'
    and entry_type in ('cash_collected', 'vendor_food_due')) = 0,
  'and the rider is charged no cash he never collected');

-- one decision, one set of money: a second outcome on that bag is refused
select t_as_authenticated('fb242000-0000-4000-8000-000000000001');
select t_assert(t_ms($q$select admin_record_refusal(
    'fb242500-0000-4000-8000-00000000000a', 'changed_mind')$q$) = 'outcome:already_recorded',
  'the admin cannot write a second outcome on the same bag');
reset role;

select t_assert((select count(*) from ledger_entries
  where order_id = 'fb242400-0000-4000-8000-00000000000a') = 5,
  'one decision wrote five rows and no more: no second fee, no second earning');
select t_assert((select count(*) from ledger_entries
  where order_id = 'fb242400-0000-4000-8000-00000000000a' and entry_type = 'refusal_fee') = 1,
  'the fee is charged once for the order');
select t_assert((select count(*) from ledger_entries
  where order_id = 'fb242400-0000-4000-8000-00000000000a' and entry_type = 'rider_earning') = 1,
  'and the rider is paid the trip once');

rollback;
