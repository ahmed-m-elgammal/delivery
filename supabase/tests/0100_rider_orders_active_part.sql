-- 0100: the rider's list carries the server's own answer to "is a part
-- unfinished".
--
-- The case that matters is the one the list cannot show. Rider A's only
-- unfinished part is held, so rider_orders returns no card for them. Before this
-- the payload said nothing about it, so the client had no way to tell "nothing
-- to do" from "something the list hides".
--
-- 0314 changed the answer for rider A, and this file follows it: a held part is
-- no longer counted as unfinished work, because it is hidden from him and cannot
-- move until an admin releases it. So the payload says false and he can go
-- offline - the trap 0314 removes. Riders B and C are unchanged: finished is
-- false, an ordinary ready part is true.
--
-- The hold is a property of the order, not of the part: 0025's trigger
-- order_parts_set_hold writes is_held from
-- (orders.needs_confirmation_call and orders.call_confirmed_at is null) on
-- every insert, so a fixture that sets is_held by hand gets false back and the
-- test then fails on the outcome, where it reads like a product bug. The held
-- part therefore gets its own unconfirmed order, and the preconditions below
-- assert the state the fixture meant to create before any outcome is checked.
--
-- Rider B's only part is delivered, so the answer there is false, not unknown.
-- Rider C has an ordinary ready part: the field agrees with the list.
-- Runs as the authenticated role. Rolls back. Ids use the fa10 prefix.
reset role;
begin;

-- No table grants here, and that is deliberate. Every row below is inserted as
-- the owner, before the role switches, and rider_orders and set_rider_online are
-- security definer with execute already granted to authenticated (0084, 0090),
-- so this file needs nothing granted. A grant it does not need would only be
-- taken back a moment later: the runner resets the authenticated role's
-- privileges after every file (tools/run_db_tests_supabase.sh), and a file that
-- grants more than it uses hides the answer to "what does this test require"
-- from the next reader.

create or replace function t_act_0100(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;

-- 1 customer, 2 rider A (held only), 3 rider B (delivered only), 4 rider C (visible)
insert into auth.users (id) values
  ('fa100000-0000-4000-8000-000000000001'), ('fa100000-0000-4000-8000-000000000002'),
  ('fa100000-0000-4000-8000-000000000003'), ('fa100000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fa100000-0000-4000-8000-000000000001', 'google', true, 'Customer One', '01000000001'),
  ('fa100000-0000-4000-8000-000000000002', 'google', true, 'Rider A', '01000000002'),
  ('fa100000-0000-4000-8000-000000000003', 'google', true, 'Rider B', '01000000003'),
  ('fa100000-0000-4000-8000-000000000004', 'google', true, 'Rider C', '01000000004');
insert into user_roles (user_id, role, status) values
  ('fa100000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fa100000-0000-4000-8000-000000000003', 'rider', 'approved'),
  ('fa100000-0000-4000-8000-000000000004', 'rider', 'approved');
insert into riders (user_id, is_online) values
  ('fa100000-0000-4000-8000-000000000002', true);
insert into vendors (id, type_code, slug, name, status) values
  ('fa101000-0000-4000-8000-00000000000a', 'restaurant', 'rd10', '{"ar": "أ", "en": "Vendor A"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fa102000-0000-4000-8000-00000000000a', 'fa101000-0000-4000-8000-00000000000a',
   'Main', 'Branch St 1', array['0222222222']);
-- order 1 is ordinary; order 2 is the one nobody confirmed by phone, which is
-- what holds every part on it
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable,
                    needs_confirmation_call) values
  ('fa103000-0000-4000-8000-000000000001', 'fa100000-0000-4000-8000-000000000001',
   '12 Nile St', '01099999999', 10000, 3125, 0, 13125, false),
  ('fa103000-0000-4000-8000-000000000002', 'fa100000-0000-4000-8000-000000000001',
   '5 Held St', '01077777777', 5000, 1000, 0, 6000, true);
-- p1 held for A (order 2), p2 delivered for B, p3 ready for C (order 1).
-- is_held is not set here: 0025's trigger owns it.
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode, status_code,
                         items_total, vendor_discount, promo_discount, rider_id, ready_at,
                         commission_pct) values
  ('fa104000-0000-4000-8000-000000000001', 'fa103000-0000-4000-8000-000000000002',
   'fa101000-0000-4000-8000-00000000000a', 'fa102000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 5000, 0, 0,
   'fa100000-0000-4000-8000-000000000002', now(), 20),
  ('fa104000-0000-4000-8000-000000000002', 'fa103000-0000-4000-8000-000000000001',
   'fa101000-0000-4000-8000-00000000000a', 'fa102000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'delivered', 5000, 0, 0,
   'fa100000-0000-4000-8000-000000000003', now(), 20),
  ('fa104000-0000-4000-8000-000000000003', 'fa103000-0000-4000-8000-000000000001',
   'fa101000-0000-4000-8000-00000000000a', 'fa102000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 5000, 0, 0,
   'fa100000-0000-4000-8000-000000000004', now(), 20);
insert into order_items (part_id, item_name, variant_label, note, quantity, unit_price, line_total, cancelled_at) values
  ('fa104000-0000-4000-8000-000000000003', '{"ar": "كشري", "en": "Koshari"}', null, null, 1, 5000, 5000, null);

-- ===== the fixture is the state the test means, checked before any outcome =====
select t_assert((select p.is_held from order_parts p
                  where p.id = 'fa104000-0000-4000-8000-000000000001'),
  'the held part really is held (0025: its order waits for a confirmation call)');
select t_assert((select o.needs_confirmation_call and o.call_confirmed_at is null
                   from orders o where o.id = 'fa103000-0000-4000-8000-000000000002'),
  'the order it sits on is the unconfirmed one, with no call confirmed');
select t_assert((select not p.is_held from order_parts p
                  where p.id = 'fa104000-0000-4000-8000-000000000003'),
  'the visible part is not held, or rider C would be the same case as rider A');
select t_assert((select p.rider_id = 'fa100000-0000-4000-8000-000000000002'
                   from order_parts p where p.id = 'fa104000-0000-4000-8000-000000000001'),
  'and the held part is assigned to rider A');

-- ===== rider A: the list is empty and the server still says active =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fa100000-0000-4000-8000-000000000002"}', false);
create temp table ra_0100 as select rider_orders() as j;
select t_assert((select j -> 'has_active_part' is not null from ra_0100),
  'the payload carries has_active_part at all');
select t_assert((select jsonb_array_length(j -> 'orders') from ra_0100) = 0,
  'a held part is not on the list');
select t_assert((select (j ->> 'has_active_part')::boolean from ra_0100) = false,
  'a held part is not unfinished work he can do, so the answer is false (0314)');
select t_assert(not (select j::text from ra_0100) like '%5 Held St%',
  'the held order still leaks nothing into the list');

-- the same seat: the rider has a riders row, and the held part is the only
-- thing that could stand in his way. It does not (0314).
select t_assert(t_act_0100($q$select set_rider_online(false)$q$) = 'ok',
  'a held part no longer refuses going offline, which is the trap 0314 removes');

-- ===== rider B: the only part is finished, so the answer is false =====
select set_config('request.jwt.claims', '{"sub":"fa100000-0000-4000-8000-000000000003"}', false);
create temp table rb_0100 as select rider_orders() as j;
select t_assert((select jsonb_array_length(j -> 'orders') from rb_0100) = 0,
  'a delivered part is not on the list');
select t_assert((select (j ->> 'has_active_part')::boolean from rb_0100) = false,
  'nothing unfinished is false, never absent');

-- ===== rider C: the ordinary case, the field agrees with the list =====
select set_config('request.jwt.claims', '{"sub":"fa100000-0000-4000-8000-000000000004"}', false);
create temp table rc_0100 as select rider_orders() as j;
select t_assert((select jsonb_array_length(j -> 'orders') from rc_0100) = 1,
  'a ready platform part is on the list');
select t_assert((select (j ->> 'has_active_part')::boolean from rc_0100) = true,
  'and the server counts it as unfinished');
select t_assert((select j -> 'orders' -> 0 ->> 'part_id' from rc_0100)
  = 'fa104000-0000-4000-8000-000000000003', 'the card is the ready one');

reset role;
rollback;
