-- 0084: a platform rider reads and moves only their own parts.
-- Refusal first: a rider asking for a part that is not theirs gets nothing,
-- and acting on it is refused the same way an unknown id is. Then the happy
-- path to delivered, with the ledger the 0060 trigger writes.
-- Runs as the authenticated role. Rolls back. Ids use the fb84 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 customer, 2 rider A, 3 rider B, 4 plain customer (no rider role), 5 rider whose role is revoked
insert into auth.users (id) values
  ('fb840000-0000-4000-8000-000000000001'), ('fb840000-0000-4000-8000-000000000002'),
  ('fb840000-0000-4000-8000-000000000003'), ('fb840000-0000-4000-8000-000000000004'),
  ('fb840000-0000-4000-8000-000000000005');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fb840000-0000-4000-8000-000000000001', 'google', true, 'Customer One', '01000000001'),
  ('fb840000-0000-4000-8000-000000000002', 'google', true, 'Rider A', '01000000002'),
  ('fb840000-0000-4000-8000-000000000003', 'google', true, 'Rider B', '01000000003'),
  ('fb840000-0000-4000-8000-000000000004', 'google', true, 'Plain Customer', '01000000004'),
  ('fb840000-0000-4000-8000-000000000005', 'google', true, 'Revoked Rider', '01000000005');
insert into user_roles (user_id, role, status) values
  ('fb840000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fb840000-0000-4000-8000-000000000003', 'rider', 'approved'),
  ('fb840000-0000-4000-8000-000000000005', 'rider', 'revoked');
insert into vendors (id, type_code, slug, name, status) values
  ('fb841000-0000-4000-8000-00000000000a', 'restaurant', 'rd-a', '{"ar": "أ", "en": "Vendor A"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fb842000-0000-4000-8000-00000000000a', 'fb841000-0000-4000-8000-00000000000a',
   'Main', 'Branch St 1', array['0222222222']);

-- order 1 (two vendors, fee 3125): p1 for rider A, ready; p2 for rider B, ready
-- order 2: p3 held for rider A; p5 platform, no rider; order 4: p4 own-rider for rider A
-- order 3: p6 for the revoked rider
insert into orders (settings_snapshot, id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable) values
  ('{"commission_pct":20}', 'fb843000-0000-4000-8000-000000000001', 'fb840000-0000-4000-8000-000000000001',
   '12 Nile St', '01099999999', 15000, 3125, 0, 18125),
  ('{"commission_pct":20}', 'fb843000-0000-4000-8000-000000000002', 'fb840000-0000-4000-8000-000000000001',
   '99 Secret St', '01088888888', 9000, 1000, 0, 10000),
  ('{"commission_pct":20}', 'fb843000-0000-4000-8000-000000000003', 'fb840000-0000-4000-8000-000000000001',
   '7 Third St', null, 1000, 0, 0, 1000),
  ('{"commission_pct":20}', 'fb843000-0000-4000-8000-000000000004', 'fb840000-0000-4000-8000-000000000001',
   '5 Own St', null, 3000, 0, 0, 3000);
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode, status_code,
                         items_total, vendor_discount, promo_discount, rider_id, ready_at, is_held,
                         commission_pct) values
  ('fb844000-0000-4000-8000-000000000001', 'fb843000-0000-4000-8000-000000000001',
   'fb841000-0000-4000-8000-00000000000a', 'fb842000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 10000, 200, 100,
   'fb840000-0000-4000-8000-000000000002', now() - interval '10 minutes', false, 20),
  ('fb844000-0000-4000-8000-000000000002', 'fb843000-0000-4000-8000-000000000001',
   'fb841000-0000-4000-8000-00000000000a', 'fb842000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 5000, 0, 0,
   'fb840000-0000-4000-8000-000000000003', now(), false, 20),
  ('fb844000-0000-4000-8000-000000000003', 'fb843000-0000-4000-8000-000000000002',
   'fb841000-0000-4000-8000-00000000000a', 'fb842000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 4000, 0, 0,
   'fb840000-0000-4000-8000-000000000002', now(), false, 20),
  ('fb844000-0000-4000-8000-000000000004', 'fb843000-0000-4000-8000-000000000004',
   'fb841000-0000-4000-8000-00000000000a', 'fb842000-0000-4000-8000-00000000000a',
   'delivery_own_rider', 'own_riders', 'ready', 3000, 0, 0,
   'fb840000-0000-4000-8000-000000000002', now(), false, 20),
  ('fb844000-0000-4000-8000-000000000005', 'fb843000-0000-4000-8000-000000000002',
   'fb841000-0000-4000-8000-00000000000a', 'fb842000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 2000, 0, 0, null, now(), false, 20),
  ('fb844000-0000-4000-8000-000000000006', 'fb843000-0000-4000-8000-000000000003',
   'fb841000-0000-4000-8000-00000000000a', 'fb842000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 1000, 0, 0,
   'fb840000-0000-4000-8000-000000000005', now(), false, 20);
-- p3 is held: the order was never confirmed by phone
update order_parts set is_held = true where id = 'fb844000-0000-4000-8000-000000000003';
insert into order_items (part_id, item_name, variant_label, note, quantity, unit_price, line_total, cancelled_at) values
  ('fb844000-0000-4000-8000-000000000001', '{"ar": "كشري", "en": "Koshari"}', '{"en": "Large"}', 'no onions', 2, 5000, 10000, null),
  ('fb844000-0000-4000-8000-000000000001', '{"ar": "ميت", "en": "Gone"}', null, null, 1, 100, 100, now()),
  ('fb844000-0000-4000-8000-000000000002', '{"ar": "بيتزا", "en": "Pizza"}', null, null, 1, 5000, 5000, null);

create or replace function t_act_080(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_act_080(text) to authenticated;

-- ===== rider A: reads =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb840000-0000-4000-8000-000000000002"}', false);
create temp table ra_list as select rider_orders() as j;
grant all on ra_list to authenticated;
select t_assert((select jsonb_array_length(j -> 'orders') from ra_list) = 1,
  'rider A sees exactly one part: not B''s, not the held one, not the own-rider one, not the unassigned one');
select t_assert((select j -> 'orders' -> 0 ->> 'part_id' from ra_list) = 'fb844000-0000-4000-8000-000000000001',
  'the one part is A''s ready platform part');
select t_assert((select j -> 'orders' -> 0 ->> 'customer_name' from ra_list) = 'Customer One', 'customer name');
select t_assert((select j -> 'orders' -> 0 ->> 'customer_phone' from ra_list) = '01099999999',
  'the phone is the order''s delivery phone');
select t_assert((select j -> 'orders' -> 0 ->> 'address_line' from ra_list) = '12 Nile St', 'address line');
select t_assert((select j -> 'orders' -> 0 ->> 'vendor_name_en' from ra_list) = 'Vendor A', 'vendor');
select t_assert((select j -> 'orders' -> 0 ->> 'branch_address' from ra_list) = 'Branch St 1', 'branch');
-- the number behind the code is asserted in 0134's test: a rider cannot read orders
select t_assert((select j -> 'orders' -> 0 ->> 'number' from ra_list) ~ '^MK-[0-9]{6,}$',
  'order code is MK- and the order number');
select t_assert((select j -> 'orders' -> 0 ->> 'status' from ra_list) = 'ready', 'current step');
select t_assert((select (j -> 'orders' -> 0 ->> 'ready_at') is not null from ra_list), 'ready_at is there for the timer');
-- cash: 10000 - 200 - 100, and never the fee
select t_assert((select (j -> 'orders' -> 0 ->> 'cash_piasters')::int from ra_list) = 9700,
  'cash to collect for the part is items minus both discounts, no fee');
select t_assert((select (j -> 'orders' -> 0 ->> 'delivery_fee_piasters')::int from ra_list) = 3125,
  'the order''s whole fee is its own field');
select t_assert((select (j -> 'orders' -> 0 ->> 'delivery_fee_collected')::boolean from ra_list) = false,
  'the fee is not collected yet');
select t_assert((select jsonb_array_length(j -> 'orders' -> 0 -> 'lines') from ra_list) = 1,
  'a cancelled line is not listed');
select t_assert(not (select j::text from ra_list) like '%01088888888%'
  and not (select j::text from ra_list) like '%Secret%', 'nothing from the held order leaks into the list');

-- ===== refusals: parts that are not A's =====
select t_assert(rider_card_json('fb844000-0000-4000-8000-000000000002') is null, 'rider B''s part: null');
select t_assert(rider_card_json('fb844000-0000-4000-8000-000000000003') is null, 'a held part: null');
select t_assert(rider_card_json('fb844000-0000-4000-8000-000000000004') is null, 'an own-rider part: null');
select t_assert(rider_card_json('fb844000-0000-4000-8000-000000000005') is null, 'an unassigned part: null');
select t_assert(rider_card_json('fb844000-0000-4000-8000-0000000000ff') is null, 'an unknown part: null');
select t_assert(rider_card_json(null) is null, 'a null part: null');
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-000000000002', 'picked_up')$q$)
  = 'rider_order:not_your_order', 'acting on rider B''s part is refused');
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-000000000003', 'picked_up')$q$)
  = 'rider_order:not_your_order', 'acting on a held part is refused');
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-000000000004', 'picked_up')$q$)
  = 'rider_order:not_your_order', 'acting on an own-rider part is refused');
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-000000000005', 'picked_up')$q$)
  = 'rider_order:not_your_order', 'acting on an unassigned part is refused');
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-0000000000ff', 'picked_up')$q$)
  = 'rider_order:not_your_order', 'an unknown part answers like someone else''s');
reset role;
select t_assert(not exists (select 1 from order_events
  where part_id in ('fb844000-0000-4000-8000-000000000002', 'fb844000-0000-4000-8000-000000000003',
                    'fb844000-0000-4000-8000-000000000004', 'fb844000-0000-4000-8000-000000000005')),
  'no refused call wrote an event');
-- the orders and users tables stay closed to a rider
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb840000-0000-4000-8000-000000000002"}', false);
select t_assert((select count(*) from orders) = 0, 'a rider cannot select orders directly');
select t_assert((select count(*) from users where id = 'fb840000-0000-4000-8000-000000000001') = 0,
  'a rider cannot select the customer directly');

-- ===== B sees only B =====
select set_config('request.jwt.claims', '{"sub":"fb840000-0000-4000-8000-000000000003"}', false);
select t_assert((rider_orders() -> 'orders' -> 0 ->> 'part_id') = 'fb844000-0000-4000-8000-000000000002'
  and jsonb_array_length(rider_orders() -> 'orders') = 1, 'rider B sees only their part');
select t_assert(rider_card_json('fb844000-0000-4000-8000-000000000001') is null, 'B cannot read A''s part');
select t_assert((rider_card_json('fb844000-0000-4000-8000-000000000002') ->> 'customer_phone') = '01099999999',
  'B reads their own');

-- ===== not a rider, signed out, role revoked =====
select set_config('request.jwt.claims', '{"sub":"fb840000-0000-4000-8000-000000000004"}', false);
select t_assert(t_act_080($q$select rider_orders()$q$) = 'rider_order:not_a_rider', 'a customer has no rider list');
select t_assert(rider_card_json('fb844000-0000-4000-8000-000000000001') is null, 'a customer gets no card');
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-000000000001', 'picked_up')$q$)
  = 'rider_order:not_your_order', 'a customer cannot act');
select set_config('request.jwt.claims', '{"sub":"fb840000-0000-4000-8000-000000000005"}', false);
select t_assert(t_act_080($q$select rider_orders()$q$) = 'rider_order:not_a_rider', 'a revoked rider has no list');
select t_assert(rider_card_json('fb844000-0000-4000-8000-000000000006') is null,
  'a revoked rider gets no card for a part still assigned to them');
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-000000000006', 'picked_up')$q$)
  = 'rider_order:not_a_rider', 'a revoked rider cannot act');
select set_config('request.jwt.claims', '', false);
select t_assert(t_act_080($q$select rider_orders()$q$) = 'rider_order:not_signed_in', 'signed out: no list');
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-000000000001', 'picked_up')$q$)
  = 'rider_order:not_signed_in', 'signed out: no action');
select t_assert(rider_card_json('fb844000-0000-4000-8000-000000000001') is null, 'signed out: no card');

-- ===== rider A: the steps =====
select set_config('request.jwt.claims', '{"sub":"fb840000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-000000000001', 'delivered')$q$)
  = 'rider_order:wrong_step', 'ready cannot jump to delivered');
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-000000000001', 'on_the_way')$q$)
  = 'rider_order:wrong_step', 'ready cannot jump to on the way');
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-000000000001', 'accepted')$q$)
  = 'rider_order:invalid_action', 'a vendor step is not a rider action');
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-000000000001', 'cancelled')$q$)
  = 'rider_order:invalid_action', 'a rider cannot cancel');
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-000000000001', null)$q$)
  = 'rider_order:invalid_action', 'a null action is refused');
select t_assert((rider_order_action('fb844000-0000-4000-8000-000000000001', 'picked_up') ->> 'status') = 'picked_up',
  'picked up');
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-000000000001', 'picked_up')$q$)
  = 'rider_order:wrong_step', 'picking up twice is refused');
select t_assert((rider_order_action('fb844000-0000-4000-8000-000000000001', 'on_the_way') ->> 'status') = 'on_the_way',
  'on the way');
select t_assert(jsonb_array_length(rider_orders() -> 'orders') = 1, 'still on my list while on the way');
select t_assert((rider_order_action('fb844000-0000-4000-8000-000000000001', 'delivered') ->> 'status') = 'delivered',
  'delivered');
select t_assert(jsonb_array_length(rider_orders() -> 'orders') = 0, 'a delivered part leaves my list');
select t_assert(t_act_080($q$select rider_order_action('fb844000-0000-4000-8000-000000000001', 'delivered')$q$)
  = 'rider_order:wrong_step', 'delivering twice is refused');
reset role;
select t_assert((select array_agg(status_code order by id) from order_events
  where part_id = 'fb844000-0000-4000-8000-000000000001') = array['picked_up', 'on_the_way', 'delivered'],
  'one event per step');
select t_assert((select count(*) from order_events where part_id = 'fb844000-0000-4000-8000-000000000001'
  and actor_role = 'rider' and actor_id = 'fb840000-0000-4000-8000-000000000002') = 3,
  'every event names the rider role and the rider');
select t_assert((select status_code from order_parts where id = 'fb844000-0000-4000-8000-000000000001') = 'delivered',
  'the part status moved through the 0026 trigger');
select t_assert((select derived_status from orders where id = 'fb843000-0000-4000-8000-000000000001') = 'ready',
  'the order follows its parts: B''s part is still ready');
-- the ledger: A delivered first, so the fee rides with A's cash entry
select t_assert((select amount from ledger_entries where part_id = 'fb844000-0000-4000-8000-000000000001'
  and entry_type = 'cash_collected') = 9700 + 3125, 'A''s cash_collected is the card cash plus the fee');
select t_assert((select account_id from ledger_entries where part_id = 'fb844000-0000-4000-8000-000000000001'
  and entry_type = 'cash_collected') = 'fb840000-0000-4000-8000-000000000002', 'the cash sits on rider A');

-- B reads their card after the fee was collected, then delivers
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb840000-0000-4000-8000-000000000003"}', false);
create temp table rb_card as select rider_card_json('fb844000-0000-4000-8000-000000000002') as c;
grant all on rb_card to authenticated;
select t_assert((select (c ->> 'cash_piasters')::int from rb_card) = 5000, 'B''s card cash is its items only');
select t_assert((select (c ->> 'delivery_fee_collected')::boolean from rb_card) = true,
  'B''s card says the fee was already collected');
select t_assert((select (c ->> 'delivery_fee_piasters')::int from rb_card) = 3125, 'and still names the fee');
select rider_order_action('fb844000-0000-4000-8000-000000000002', 'picked_up');
select rider_order_action('fb844000-0000-4000-8000-000000000002', 'on_the_way');
select rider_order_action('fb844000-0000-4000-8000-000000000002', 'delivered');
reset role;
-- the invariant: ledger cash for the order = card cash for both parts + the fee, and the fee once
select t_assert((select sum(amount) from ledger_entries where order_id = 'fb843000-0000-4000-8000-000000000001'
  and entry_type = 'cash_collected') = (9700 + 5000) + 3125,
  'sum of cash_collected = sum of the cards'' cash + the fee');
select t_assert((select count(*) from ledger_entries where order_id = 'fb843000-0000-4000-8000-000000000001'
  and entry_type = 'platform_fee') = 1, 'the fee is written once');
select t_assert((select amount from ledger_entries where part_id = 'fb844000-0000-4000-8000-000000000002'
  and entry_type = 'cash_collected') = 5000, 'B''s cash_collected is its items only');

-- earnings: the fee minus the commission, written negative (0013, 0015). The
-- fee rode with A's part, so A carries the earning and B carries none.
select t_assert((select amount from ledger_entries where part_id = 'fb844000-0000-4000-8000-000000000001'
  and entry_type = 'rider_earning') = -2500,
  'A''s earning is 3125 minus the 20% commission, written as a negative row');
select t_assert(coalesce((select amount from ledger_entries
  where part_id = 'fb844000-0000-4000-8000-000000000002' and entry_type = 'rider_earning'), 0) = 0,
  'a part that carried no fee earns nothing');

-- a hand-in is the only thing that takes the balance back down (0059)
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where account_type = 'rider' and account_id = 'fb840000-0000-4000-8000-000000000002') = 10325,
  'A owes the cash taken plus the fee, less the earning');
insert into settlements (account_type, account_id, amount, note)
  values ('rider', 'fb840000-0000-4000-8000-000000000002', 10325, 'hand in');
insert into ledger_entries (account_type, account_id, entry_type, amount, settlement_id)
  select 'rider', 'fb840000-0000-4000-8000-000000000002', 'settlement', -10325, id
    from settlements where account_type = 'rider'
     and account_id = 'fb840000-0000-4000-8000-000000000002';
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where account_type = 'rider' and account_id = 'fb840000-0000-4000-8000-000000000002') = 0,
  'a hand-in for exactly what the rider owes takes the balance to zero');

-- a delivered event on a part with no rider writes no money: the guard is the
-- rider on the part, not the actor on the event (0060). p5 is unassigned.
insert into order_events (order_id, part_id, status_code, actor_role, actor_id) values
  ('fb843000-0000-4000-8000-000000000002', 'fb844000-0000-4000-8000-000000000005', 'picked_up', 'rider', null),
  ('fb843000-0000-4000-8000-000000000002', 'fb844000-0000-4000-8000-000000000005', 'on_the_way', 'rider', null),
  ('fb843000-0000-4000-8000-000000000002', 'fb844000-0000-4000-8000-000000000005', 'delivered', 'rider', null);
select t_assert(not exists (select 1 from ledger_entries
  where part_id = 'fb844000-0000-4000-8000-000000000005'),
  'an unassigned part delivered by a hand-made event writes no money');
rollback;
