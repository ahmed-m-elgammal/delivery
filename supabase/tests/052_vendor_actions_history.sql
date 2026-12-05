-- 0058: the vendor finishing its own orders, and the day's history.
-- Pickup parts go ready_for_pickup -> collected; own-rider parts go ready ->
-- picked_up -> on_the_way -> delivered; a platform-rider part refuses the
-- vendor's own steps; the board keeps an own-rider part until it is delivered;
-- the history returns the Cairo day with its reconcile and no money for the
-- platform on pickup or own-rider parts.
-- Runs as the authenticated role. Rolls back. Ids no other test uses.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fd700000-0000-4000-8000-000000000001'),
  ('fd700000-0000-4000-8000-000000000002'),
  ('fd700000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fd700000-0000-4000-8000-000000000001', 'google', true, 'Actions vendor staff', '01000000031'),
  ('fd700000-0000-4000-8000-000000000002', 'google', true, 'Actions other staff', '01000000032'),
  ('fd700000-0000-4000-8000-000000000003', 'google', true, 'Actions customer', '01000000033');
insert into vendors (id, type_code, slug, name, status) values
  ('fd710000-0000-4000-8000-00000000000a', 'restaurant', 'act-a', '{"ar": "أ", "en": "A"}', 'active'),
  ('fd710000-0000-4000-8000-00000000000b', 'restaurant', 'act-b', '{"ar": "ب", "en": "B"}', 'active');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('fd720000-0000-4000-8000-00000000000a', 'fd710000-0000-4000-8000-00000000000a', 'main', 20),
  ('fd720000-0000-4000-8000-00000000000b', 'fd710000-0000-4000-8000-00000000000b', 'main', 20);
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fd710000-0000-4000-8000-00000000000a', 'fd700000-0000-4000-8000-000000000001', 'owner'),
  ('fd710000-0000-4000-8000-00000000000b', 'fd700000-0000-4000-8000-000000000002', 'owner');

insert into orders (id, customer_id, address_line, address_phone) values
  ('fd730000-0000-4000-8000-000000000001', 'fd700000-0000-4000-8000-000000000003', 'Act St', '01099999971'),
  ('fd730000-0000-4000-8000-000000000002', 'fd700000-0000-4000-8000-000000000003', null, null),
  ('fd730000-0000-4000-8000-000000000003', 'fd700000-0000-4000-8000-000000000003', 'Act 3', null);
-- p1 pickup waiting at the counter, p2 own rider ready, p3 platform ready,
-- p4 pickup still preparing, p5 own rider still new, p6 rejected
insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, delivery_mode,
                         flow_code, status_code, items_total, prep_time_min) values
  ('fd740000-0000-4000-8000-000000000001', 'fd730000-0000-4000-8000-000000000001',
   'fd710000-0000-4000-8000-00000000000a', 'fd720000-0000-4000-8000-00000000000a',
   'pickup', null, 'pickup', 'ready_for_pickup', 4000, 20),
  ('fd740000-0000-4000-8000-000000000002', 'fd730000-0000-4000-8000-000000000002',
   'fd710000-0000-4000-8000-00000000000a', 'fd720000-0000-4000-8000-00000000000a',
   'delivery', 'own_riders', 'delivery_own_rider', 'ready', 5000, 20),
  ('fd740000-0000-4000-8000-000000000003', 'fd730000-0000-4000-8000-000000000003',
   'fd710000-0000-4000-8000-00000000000a', 'fd720000-0000-4000-8000-00000000000a',
   'delivery', 'platform_riders', 'delivery_platform', 'ready', 3000, 20),
  ('fd740000-0000-4000-8000-000000000004', 'fd730000-0000-4000-8000-000000000001',
   'fd710000-0000-4000-8000-00000000000a', 'fd720000-0000-4000-8000-00000000000a',
   'pickup', null, 'pickup', 'preparing', 2500, 20),
  ('fd740000-0000-4000-8000-000000000005', 'fd730000-0000-4000-8000-000000000002',
   'fd710000-0000-4000-8000-00000000000a', 'fd720000-0000-4000-8000-00000000000a',
   'delivery', 'own_riders', 'delivery_own_rider', 'placed', 1000, 20),
  ('fd740000-0000-4000-8000-000000000006', 'fd730000-0000-4000-8000-000000000003',
   'fd710000-0000-4000-8000-00000000000a', 'fd720000-0000-4000-8000-00000000000a',
   'delivery', 'platform_riders', 'delivery_platform', 'rejected', 1500, 20),
  ('fd740000-0000-4000-8000-000000000007', 'fd730000-0000-4000-8000-000000000003',
   'fd710000-0000-4000-8000-00000000000a', 'fd720000-0000-4000-8000-00000000000a',
   'delivery', 'platform_riders', 'delivery_platform', 'delivered', 2000, 20);
insert into order_items (part_id, item_name, quantity, unit_price, line_total, cancelled_at) values
  ('fd740000-0000-4000-8000-000000000001', '{"ar": "كشري", "en": "Koshari"}', 1, 4000, 4000, null),
  ('fd740000-0000-4000-8000-000000000002', '{"ar": "شاورما", "en": "Shawarma"}', 1, 5000, 5000, null),
  ('fd740000-0000-4000-8000-000000000003', '{"ar": "بيتزا", "en": "Pizza"}', 1, 3000, 3000, null),
  ('fd740000-0000-4000-8000-000000000004', '{"ar": "فول", "en": "Foul"}', 1, 2500, 2500, null),
  ('fd740000-0000-4000-8000-000000000005', '{"ar": "عصير", "en": "Juice"}', 1, 1000, 1000, null),
  ('fd740000-0000-4000-8000-000000000006', '{"ar": "كنافة", "en": "Konafa"}', 1, 1500, 1500, null),
  ('fd740000-0000-4000-8000-000000000007', '{"ar": "مياه", "en": "Water"}', 1, 2000, 2000, null);

create or replace function t_act_052(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_act_052(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd700000-0000-4000-8000-000000000001"}', false);

-- pickup: ready_for_pickup -> collected
select t_assert((vendor_order_action('fd740000-0000-4000-8000-000000000001', 'collected')
  ->> 'status') = 'collected', 'a pickup part is collected');
reset role;
select t_assert((select status_code from order_parts where id = 'fd740000-0000-4000-8000-000000000001')
  = 'collected', 'collected is written on the part');
select t_assert((select array_agg(status_code) from order_events
  where part_id = 'fd740000-0000-4000-8000-000000000001') = array['collected'],
  'one event, the step the vendor set');
select t_assert((select actor_role from order_events
  where part_id = 'fd740000-0000-4000-8000-000000000001') = 'vendor_staff',
  'the event names the vendor role');
select t_assert((select derived_status from orders where id = 'fd730000-0000-4000-8000-000000000001')
  = 'preparing', 'the order follows its parts, not this one alone');
select t_assert(not exists (select 1 from ledger_entries
  where part_id = 'fd740000-0000-4000-8000-000000000001'),
  'a pickup part writes no ledger entry');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd700000-0000-4000-8000-000000000001"}', false);
select t_assert(vendor_board_card('fd740000-0000-4000-8000-000000000001') is null,
  'a collected part leaves the board');
select t_assert(t_act_052($q$select vendor_order_action('fd740000-0000-4000-8000-000000000001', 'collected')$q$)
  = 'vendor_order:wrong_step', 'collecting twice is refused');

-- own rider: ready -> picked_up -> on_the_way -> delivered
create temp table va_card as
  select vendor_order_action('fd740000-0000-4000-8000-000000000002', 'picked_up') as c;
grant all on va_card to authenticated;
select t_assert((select c ->> 'status' from va_card) = 'picked_up', 'an own-rider part is picked up');
select t_assert((select c ->> 'delivery_mode' from va_card) = 'own_riders',
  'the card says whose rider it is');
select t_assert((select c ->> 'fulfilment' from va_card) = 'delivery', 'the card says it is a delivery');
select t_assert((vendor_board_card('fd740000-0000-4000-8000-000000000002') ->> 'status') = 'picked_up',
  'a picked up own-rider part stays on the board');
select t_assert((vendor_order_action('fd740000-0000-4000-8000-000000000002', 'on_the_way')
  ->> 'status') = 'on_the_way', 'an own-rider part goes on the way');
select t_assert((vendor_board_card('fd740000-0000-4000-8000-000000000002') ->> 'status') = 'on_the_way',
  'it stays on the board while it is on the way');
select t_assert(jsonb_array_length(vendor_board('fd720000-0000-4000-8000-00000000000a') -> 'orders') = 4,
  'the board carries four parts: the collected one left it');
select t_assert((vendor_order_action('fd740000-0000-4000-8000-000000000002', 'delivered')
  ->> 'status') = 'delivered', 'an own-rider part is delivered');
reset role;
select t_assert((select derived_status from orders where id = 'fd730000-0000-4000-8000-000000000002')
  = 'placed', 'the order still has a part at placed');
select t_assert(not exists (select 1 from ledger_entries
  where part_id = 'fd740000-0000-4000-8000-000000000002'),
  'an own-rider delivery writes no ledger entry for the platform');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd700000-0000-4000-8000-000000000001"}', false);
select t_assert(vendor_board_card('fd740000-0000-4000-8000-000000000002') is null,
  'a delivered part leaves the board');
select t_assert(t_act_052($q$select vendor_order_action('fd740000-0000-4000-8000-000000000002', 'delivered')$q$)
  = 'vendor_order:wrong_step', 'delivering twice is refused');

-- the platform's rider owns those steps, and the step order is enforced
select t_assert(t_act_052($q$select vendor_order_action('fd740000-0000-4000-8000-000000000003', 'picked_up')$q$)
  = 'vendor_order:not_own_rider', 'a platform-rider part refuses the vendor''s picked up');
select t_assert(t_act_052($q$select vendor_order_action('fd740000-0000-4000-8000-000000000005', 'picked_up')$q$)
  = 'vendor_order:wrong_step', 'a new own-rider part cannot be picked up before it is ready');
select t_assert(t_act_052($q$select vendor_order_action('fd740000-0000-4000-8000-000000000003', 'collected')$q$)
  = 'vendor_order:not_pickup', 'a delivery part cannot be collected');
select t_assert(t_act_052($q$select vendor_order_action('fd740000-0000-4000-8000-000000000004', 'collected')$q$)
  = 'vendor_order:wrong_step', 'a pickup part cannot be collected before it is ready');
select t_assert(t_act_052($q$select vendor_order_action('fd740000-0000-4000-8000-000000000004', 'on_the_way')$q$)
  = 'vendor_order:not_own_rider', 'a pickup part has no on the way');

-- the day's history and its reconcile
create temp table va_hist as
  select vendor_order_history('fd720000-0000-4000-8000-00000000000a',
                              (now() at time zone 'Africa/Cairo')::date) as h;
grant all on va_hist to authenticated;
select t_assert(jsonb_array_length((select h -> 'orders' from va_hist)) = 7,
  'the day lists every part of the branch, finished or not');
select t_assert((select (h #>> '{totals,orders}')::int from va_hist) = 7, 'seven parts counted');
select t_assert((select (h #>> '{totals,sold_piasters}')::bigint from va_hist) = 17500,
  'sold is every part that is not a cancel or a reject');
select t_assert((select (h #>> '{totals,collected_piasters}')::bigint from va_hist) = 11000,
  'collected is the parts that reached a normal last step');
select t_assert((select (h #>> '{totals,pickup_piasters}')::bigint from va_hist) = 4000,
  'the pickup cash the branch took');
select t_assert((select (h #>> '{totals,own_rider_piasters}')::bigint from va_hist) = 5000,
  'the cash the vendor''s own rider took');
select t_assert((select (h #>> '{totals,platform_piasters}')::bigint from va_hist) = 2000,
  'what a platform rider carried is not the branch''s cash');
select t_assert((select (h #>> '{totals,open_piasters}')::bigint from va_hist) = 6500,
  'the parts still open');
select t_assert((select (h #>> '{totals,lost_piasters}')::bigint from va_hist) = 1500,
  'what a reject cost the branch');
select t_assert((select (h #>> '{totals,rejected}')::int from va_hist) = 1, 'one reject counted');
select t_assert((select h ->> 'day' from va_hist) = (now() at time zone 'Africa/Cairo')::date::text,
  'the day is the Cairo day, not the server day');
select t_assert((select count(*) from jsonb_array_elements((select h -> 'orders' from va_hist)) o
  where o ->> 'cash_holder' = 'vendor') = 4,
  'pickup and own-rider parts put the cash in the branch''s hand');
select t_assert((select count(*) from jsonb_array_elements((select h -> 'orders' from va_hist)) o
  where o ->> 'cash_holder' = 'rider') = 3,
  'platform-rider parts put it in the rider''s hand');

-- 0098: a part cancelled as a whole keeps its lines on the card and the history
reset role;
select t_assert(jsonb_array_length(vendor_card_json('fd740000-0000-4000-8000-000000000003') -> 'lines') = 1,
  'a live part lists its line');
update order_items set cancelled_at = now() where part_id = 'fd740000-0000-4000-8000-000000000003';
select t_assert(jsonb_array_length(vendor_card_json('fd740000-0000-4000-8000-000000000003') -> 'lines') = 0,
  'a line cancelled inside a live part drops out of the card');
update order_parts set status_code = 'cancelled' where id = 'fd740000-0000-4000-8000-000000000003';
select t_assert(jsonb_array_length(vendor_card_json('fd740000-0000-4000-8000-000000000003') -> 'lines') = 1,
  'a part cancelled as a whole keeps its line on the card');
select t_assert((vendor_card_json('fd740000-0000-4000-8000-000000000003') ->> 'item_count')::int = 1,
  'and still counts what was ordered');
select t_assert((select (o ->> 'item_count')::int
                   from jsonb_array_elements(vendor_order_history(
                          'fd720000-0000-4000-8000-00000000000a',
                          (now() at time zone 'Africa/Cairo')::date) -> 'orders') o
                  where o ->> 'part_id' = 'fd740000-0000-4000-8000-000000000003') = 1,
  'the day history counts the cancelled part''s line');
-- 0099: a rejected part is a part that ended, so its lines stay on the card
update order_items set cancelled_at = now() where part_id = 'fd740000-0000-4000-8000-000000000006';
select t_assert(jsonb_array_length(vendor_card_json('fd740000-0000-4000-8000-000000000006') -> 'lines') = 1,
  'a rejected part keeps its line on the card');
select t_assert((vendor_card_json('fd740000-0000-4000-8000-000000000006') ->> 'item_count')::int = 1,
  'and still counts it');
set role authenticated;
-- another day is empty, and another vendor cannot read this one
select t_assert(jsonb_array_length(vendor_order_history('fd720000-0000-4000-8000-00000000000a',
  (now() at time zone 'Africa/Cairo')::date - 1) -> 'orders') = 0,
  'yesterday has no orders');
select t_assert(t_act_052($q$select vendor_order_history('fd720000-0000-4000-8000-00000000000b', null)$q$)
  = 'vendor_order:not_your_order', 'another vendor''s history is refused');
select t_assert(t_act_052($q$select vendor_order_history('fd720000-0000-4000-8000-0000000000ff', null)$q$)
  = 'vendor_order:not_your_order', 'an unknown branch answers like a foreign one');
select set_config('request.jwt.claims', '{"sub":"fd700000-0000-4000-8000-000000000003"}', false);
select t_assert(t_act_052($q$select vendor_order_history('fd720000-0000-4000-8000-00000000000a', null)$q$)
  = 'vendor_order:not_your_order', 'a customer cannot read the branch history');
select t_assert(t_act_052($q$select vendor_order_action('fd740000-0000-4000-8000-000000000003', 'ready')$q$)
  = 'vendor_order:not_your_order', 'a customer cannot act as the vendor');

-- grants
select t_assert(not has_function_privilege('anon', 'vendor_order_history(uuid, date)', 'execute'),
  'anon cannot read a history');
select t_assert(not has_function_privilege('anon', 'vendor_order_action(uuid, text, integer)', 'execute'),
  'anon cannot act');
select t_assert(has_function_privilege('authenticated', 'vendor_order_history(uuid, date)', 'execute'),
  'a signed-in session can read its history');
select t_assert(not has_function_privilege('authenticated', 'vendor_card_json(uuid)', 'execute'),
  'the shaper stays uncallable');

reset role;
drop table va_card, va_hist;
rollback;
