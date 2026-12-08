-- 0050: vendor live orders. The board snapshot and card, the three actions,
-- the events they append, and who is refused. Runs as the authenticated role.
-- Rolls back. Rows are inserted directly (no place_order), with ids that no
-- other test uses.
-- the single-session runner can hand this file the role the previous test
-- left set; this test needs the owner for its fixtures.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fd500000-0000-4000-8000-000000000001'),
  ('fd500000-0000-4000-8000-000000000002'),
  ('fd500000-0000-4000-8000-000000000003'),
  ('fd500000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fd500000-0000-4000-8000-000000000001', 'google', true, 'Vendor A staff', '01000000011'),
  ('fd500000-0000-4000-8000-000000000002', 'google', true, 'Vendor B staff', '01000000012'),
  ('fd500000-0000-4000-8000-000000000003', 'google', true, 'Test Customer', '01000000013'),
  ('fd500000-0000-4000-8000-000000000004', 'google', true, 'Held Customer', '01000000014');
insert into vendors (id, type_code, slug, name, status) values
  ('fd510000-0000-4000-8000-00000000000a', 'restaurant', 'vo-a', '{"ar": "أ", "en": "A"}', 'active'),
  ('fd510000-0000-4000-8000-00000000000b', 'restaurant', 'vo-b', '{"ar": "ب", "en": "B"}', 'active');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('fd520000-0000-4000-8000-00000000000a', 'fd510000-0000-4000-8000-00000000000a', 'main', 20),
  ('fd520000-0000-4000-8000-00000000000b', 'fd510000-0000-4000-8000-00000000000b', 'main', 20);
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fd510000-0000-4000-8000-00000000000a', 'fd500000-0000-4000-8000-000000000001', 'owner'),
  ('fd510000-0000-4000-8000-00000000000b', 'fd500000-0000-4000-8000-000000000002', 'owner');

-- orders: 1 delivery, 2 delivery (rejected later), 3 pickup, 4 held, 5 delivery for B
insert into orders (id, customer_id, address_line, address_phone, needs_confirmation_call) values
  ('fd530000-0000-4000-8000-000000000001', 'fd500000-0000-4000-8000-000000000003', 'El Salam St', '01099999991', false),
  ('fd530000-0000-4000-8000-000000000002', 'fd500000-0000-4000-8000-000000000003', 'El Bahr St', null, false),
  ('fd530000-0000-4000-8000-000000000003', 'fd500000-0000-4000-8000-000000000003', null, null, false),
  ('fd530000-0000-4000-8000-000000000004', 'fd500000-0000-4000-8000-000000000004', 'Held St', '01099999994', true),
  ('fd530000-0000-4000-8000-000000000005', 'fd500000-0000-4000-8000-000000000003', 'B St', '01099999995', false);
insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, flow_code, status_code, items_total, prep_time_min) values
  ('fd540000-0000-4000-8000-000000000001', 'fd530000-0000-4000-8000-000000000001', 'fd510000-0000-4000-8000-00000000000a', 'fd520000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 'placed', 8500, 20),
  ('fd540000-0000-4000-8000-000000000002', 'fd530000-0000-4000-8000-000000000002', 'fd510000-0000-4000-8000-00000000000a', 'fd520000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 'placed', 3000, 20),
  ('fd540000-0000-4000-8000-000000000003', 'fd530000-0000-4000-8000-000000000003', 'fd510000-0000-4000-8000-00000000000a', 'fd520000-0000-4000-8000-00000000000a', 'pickup', 'pickup', 'placed', 4000, 20),
  ('fd540000-0000-4000-8000-000000000004', 'fd530000-0000-4000-8000-000000000004', 'fd510000-0000-4000-8000-00000000000a', 'fd520000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 'placed', 5000, 20),
  ('fd540000-0000-4000-8000-000000000005', 'fd530000-0000-4000-8000-000000000005', 'fd510000-0000-4000-8000-00000000000b', 'fd520000-0000-4000-8000-00000000000b', 'delivery', 'delivery_platform', 'placed', 1000, 20);
insert into order_events (order_id, part_id, status_code, actor_role)
  select order_id, id, 'placed', 'system' from order_parts where id::text like 'fd540000-%';
insert into order_items (part_id, item_name, quantity, unit_price, line_total, cancelled_at) values
  ('fd540000-0000-4000-8000-000000000001', '{"ar": "شاورما", "en": "Shawarma"}', 2, 3000, 6000, null),
  ('fd540000-0000-4000-8000-000000000001', '{"ar": "بيبسي", "en": "Pepsi"}', 1, 2500, 2500, null),
  ('fd540000-0000-4000-8000-000000000001', '{"ar": "ملغي", "en": "Cancelled"}', 9, 100, 900, now()),
  ('fd540000-0000-4000-8000-000000000002', '{"ar": "فراخ"}', 1, 3000, 3000, null),
  ('fd540000-0000-4000-8000-000000000003', '{"ar": "كشري", "en": "Koshari"}', 1, 4000, 4000, null),
  ('fd540000-0000-4000-8000-000000000004', '{"ar": "سري", "en": "Held"}', 1, 5000, 5000, null),
  ('fd540000-0000-4000-8000-000000000005', '{"ar": "ب", "en": "B"}', 1, 1000, 1000, null);

create or replace function t_vo(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_vo(text) to authenticated;

select t_assert(exists (select 1 from pg_publication_tables
  where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'order_parts'),
  'order_parts is in the realtime publication');
select t_assert(exists (select 1 from pg_publication_tables
  where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'orders'),
  'orders is still in the realtime publication (0038)');

-- order_code is not executable by a client (0134): read the code as the owner
create temp table vo_code as
  select order_code('fd530000-0000-4000-8000-000000000001') as c;
grant select on vo_code to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd500000-0000-4000-8000-000000000001"}', false);

-- the snapshot: three active cards of branch A, the held one hidden
select t_assert(jsonb_array_length(vendor_board('fd520000-0000-4000-8000-00000000000a') -> 'orders') = 3,
  'the board shows the branch''s active parts and hides the held one');
select t_assert((select bool_and(c ->> 'part_id' <> 'fd540000-0000-4000-8000-000000000004')
  from jsonb_array_elements(vendor_board('fd520000-0000-4000-8000-00000000000a') -> 'orders') c),
  'a held part is not on the board');
create temp table vo_card as
  select vendor_board_card('fd540000-0000-4000-8000-000000000001') as c;
grant all on vo_card to authenticated;
select t_assert((select c ->> 'customer_name' from vo_card) = 'Test Customer', 'card carries the customer name');
select t_assert((select c ->> 'customer_phone' from vo_card) = '01099999991', 'card carries the address phone');
select t_assert((select c ->> 'customer_phone' from vo_card where false) is null, 'no row, no phone');
select t_assert((select (c ->> 'item_count')::int from vo_card) = 3, 'item count skips cancelled lines');
select t_assert((select jsonb_array_length(c -> 'lines') from vo_card) = 2, 'lines skip cancelled lines');
select t_assert((select (c ->> 'total_piasters')::bigint from vo_card) = 8500, 'total is the part items total');
select t_assert((select c ->> 'accept_deadline_at' from vo_card) is not null, 'a new part has an accept deadline');
select t_assert((select c ->> 'number' from vo_card) ~ '^MK-[0-9]{6,}$', 'the number is the MK- order code');
select t_assert((select c ->> 'number' from vo_card) = (select c from vo_code),
  'the card shows order_code of its order');
select t_assert(order_code_legacy('fd530000-0000-4000-8000-000000000001') = 'MK-FD5300',
  'order_code_legacy is the MK- plus six uppercase hex that was printed before 0134');
-- the second order has no phone on the address: falls back to the user's phone
select t_assert((vendor_board_card('fd540000-0000-4000-8000-000000000002') ->> 'customer_phone') = '01000000013',
  'phone falls back to the profile phone');
select t_assert((vendor_board('fd520000-0000-4000-8000-00000000000a') ->> 'today_sales_piasters')::bigint = 0,
  'nothing accepted yet, no sales today');

-- refusals
select t_assert(t_vo($q$select vendor_board('fd520000-0000-4000-8000-00000000000b')$q$) = 'vendor_order:not_your_order',
  'another vendor''s board is refused');
select t_assert(vendor_board_card('fd540000-0000-4000-8000-000000000005') is null, 'another vendor''s card is null');
select t_assert(vendor_board_card('fd540000-0000-4000-8000-000000000004') is null, 'a held card is null');
select t_assert(t_vo($q$select vendor_order_action('fd540000-0000-4000-8000-000000000005', 'accept')$q$) = 'vendor_order:not_your_order',
  'cannot act on another vendor''s part');
select t_assert(t_vo($q$select vendor_order_action('fd540000-0000-4000-8000-000000000004', 'accept')$q$) = 'vendor_order:not_your_order',
  'cannot act on a held part');
select t_assert(t_vo($q$select vendor_order_action('fd540000-0000-4000-8000-0000000000ff', 'accept')$q$) = 'vendor_order:not_your_order',
  'an unknown part answers like a foreign one');
select t_assert(t_vo($q$select vendor_order_action('fd540000-0000-4000-8000-000000000001', 'delete')$q$) = 'vendor_order:invalid_action',
  'unknown action refused');
select t_assert(t_vo($q$select vendor_order_action('fd540000-0000-4000-8000-000000000001', 'ready')$q$) = 'vendor_order:not_preparing',
  'cannot mark a new part ready');
select t_assert(t_vo($q$select vendor_order_action('fd540000-0000-4000-8000-000000000001', 'accept', 0)$q$) = 'vendor_order:invalid_prep',
  'prep time below 1 refused');
select t_assert(t_vo($q$select vendor_order_action('fd540000-0000-4000-8000-000000000001', 'accept', 241)$q$) = 'vendor_order:invalid_prep',
  'prep time above 240 refused');

-- accept
create temp table vo_res as
  select vendor_order_action('fd540000-0000-4000-8000-000000000001', 'accept', 25) as c;
grant all on vo_res to authenticated;
select t_assert((select c ->> 'status' from vo_res) = 'preparing', 'accept answers with the preparing card');
select t_assert((select c ->> 'accept_deadline_at' from vo_res) is null, 'no deadline once accepted');
select t_assert((select (c ->> 'prep_minutes')::int from vo_res) = 25, 'accept stores the prep time');
select t_assert((select c ->> 'accepted_at' from vo_res) is not null, 'accepted_at is set');
reset role;
select t_assert((select derived_status from orders where id = 'fd530000-0000-4000-8000-000000000001') = 'preparing',
  'the order status follows');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd500000-0000-4000-8000-000000000001"}', false);
select t_assert((select array_agg(status_code order by id) from order_events
   where part_id = 'fd540000-0000-4000-8000-000000000001') = array['placed', 'accepted', 'preparing'],
  'accept appended accepted and preparing events');
select t_assert((select bool_and(actor_id = 'fd500000-0000-4000-8000-000000000001' and actor_role = 'vendor_staff')
   from order_events where part_id = 'fd540000-0000-4000-8000-000000000001' and status_code <> 'placed'),
  'events name the vendor staff as actor');
select t_assert(t_vo($q$select vendor_order_action('fd540000-0000-4000-8000-000000000001', 'accept')$q$) = 'vendor_order:not_new',
  'accept twice refused');
-- 0147, Ali 8 Dec 2026: a reject after the accept is no longer refused while
-- no rider is assigned to the order, so the assertion that pinned that refusal
-- is gone. tests/106_vendor_reject_before_rider.sql is where the new rule is
-- proved, including that it still refuses once a rider has the order.
select t_assert((vendor_board('fd520000-0000-4000-8000-00000000000a') ->> 'today_sales_piasters')::bigint = 8500,
  'an accepted part counts in today''s sales');

-- ready (delivery) and ready_for_pickup (pickup)
select t_assert((vendor_order_action('fd540000-0000-4000-8000-000000000001', 'ready') ->> 'status') = 'ready',
  'delivery part becomes ready');
select vendor_order_action('fd540000-0000-4000-8000-000000000003', 'accept');
select t_assert((vendor_order_action('fd540000-0000-4000-8000-000000000003', 'ready') ->> 'status') = 'ready_for_pickup',
  'pickup part becomes ready_for_pickup');
select t_assert(t_vo($q$select vendor_order_action('fd540000-0000-4000-8000-000000000001', 'ready')$q$) = 'vendor_order:not_preparing',
  'ready twice refused');

-- reject
select vendor_order_action('fd540000-0000-4000-8000-000000000002', 'reject');
select t_assert((select status_code from order_parts where id = 'fd540000-0000-4000-8000-000000000002') = 'rejected',
  'reject sets rejected');
select t_assert(vendor_board_card('fd540000-0000-4000-8000-000000000002') is null, 'a rejected part leaves the board');
reset role;
select t_assert((select derived_status from orders where id = 'fd530000-0000-4000-8000-000000000002') = 'cancelled',
  'a fully rejected order is cancelled');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd500000-0000-4000-8000-000000000001"}', false);
select t_assert(jsonb_array_length(vendor_board('fd520000-0000-4000-8000-00000000000a') -> 'orders') = 2,
  'two parts remain on the board');

-- the other vendor and the customer cannot act; anon cannot call at all
select set_config('request.jwt.claims', '{"sub":"fd500000-0000-4000-8000-000000000003"}', false);
select t_assert(t_vo($q$select vendor_order_action('fd540000-0000-4000-8000-000000000005', 'accept')$q$) = 'vendor_order:not_your_order',
  'a customer cannot act as a vendor');
select set_config('request.jwt.claims', '{"sub":"fd500000-0000-4000-8000-000000000002"}', false);
select t_assert((vendor_order_action('fd540000-0000-4000-8000-000000000005', 'accept') ->> 'status') = 'preparing',
  'vendor B acts on its own part');
select t_assert(not has_function_privilege('anon', 'vendor_board(uuid)', 'execute'), 'anon cannot read the board');
select t_assert(not has_function_privilege('anon', 'vendor_order_action(uuid, text, integer)', 'execute'), 'anon cannot act');
select t_assert(not has_function_privilege('authenticated', 'vendor_card_json(uuid)', 'execute'),
  'the shaper is not callable by clients');
select t_assert(has_function_privilege('authenticated', 'vendor_order_action(uuid, text, integer)', 'execute'),
  'a signed-in session can act');

reset role;
drop table vo_card, vo_res;
rollback;
