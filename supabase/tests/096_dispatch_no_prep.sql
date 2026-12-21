-- 0121: a part with nothing to prepare reaches a rider at placement.
--
-- Holds down the wider question part_waiting_for_rider now asks, and the three
-- readers that must agree with it: the pool a rider reads, the policy that lets
-- them select the part, and the claim that assigns it. A part that needs
-- preparation is unchanged, and the five-argument form 0102 left for
-- admin_stuck_orders and 092 answers as it always did.
--
-- Self-contained: every user, vendor and branch is created here on ids no other
-- file uses (fd96), and the file rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '5' where key = 'cancel_window_min';
update settings set value = 'false' where key = 'multi_vendor_cart_enabled';

-- ===== the question itself =====
select t_assert(part_waiting_for_rider('delivery', 'platform_riders', 'accepted', null, false, false),
  'an accepted part with nothing to prepare is waiting for a rider');
select t_assert(not part_waiting_for_rider('delivery', 'platform_riders', 'accepted', null, false, true),
  'an accepted part that needed preparation is not: it is on its way to ready');
select t_assert(part_waiting_for_rider('delivery', 'platform_riders', 'ready', null, false, true),
  'a ready part that needed preparation still is');
select t_assert(part_waiting_for_rider('delivery', 'platform_riders', 'ready', null, false, null),
  'a part with no answer recorded still is, as 0102 had it');
select t_assert(not part_waiting_for_rider('delivery', 'platform_riders', 'accepted',
                                           'fd960000-0000-4000-8000-000000000009', false, false),
  'a part already taken is not');
select t_assert(not part_waiting_for_rider('delivery', 'platform_riders', 'accepted', null, true, false),
  'a held part is not');
select t_assert(not part_waiting_for_rider('pickup', 'platform_riders', 'accepted', null, false, false),
  'a pickup is not');
select t_assert(not part_waiting_for_rider('delivery', 'own_riders', 'accepted', null, false, false),
  'a vendor rider bag is not');
select t_assert(not part_waiting_for_rider('delivery', 'platform_riders', 'accepted', null, false),
  'the five argument form is untouched: it only ever asked about a part that needed preparation');

-- ===== fixture =====
insert into auth.users (id) values
  ('fd960000-0000-4000-8000-000000000001'),
  ('fd960000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fd960000-0000-4000-8000-000000000001', 'google', true, 'Customer', '01096000001'),
  ('fd960000-0000-4000-8000-000000000002', 'google', true, 'Rider', '01096000002');
insert into user_roles (user_id, role, status) values
  ('fd960000-0000-4000-8000-000000000002', 'rider', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fd960000-0000-4000-8000-000000000002', true, null);
insert into addresses (id, user_id, line, phone, location) values
  ('fd96a000-0000-4000-8000-000000000001', 'fd960000-0000-4000-8000-000000000001',
   'A street', '01096000001', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fd96b000-0000-4000-8000-00000000000a', 'market', 'fd96-a', '{"en": "A"}',
   'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fd96c000-0000-4000-8000-00000000000a', 'fd96b000-0000-4000-8000-00000000000a',
   'main', 'Near St', array['0229600000'], ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fd96c000-0000-4000-8000-00000000000a', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into items (id, vendor_id, name, needs_preparation) values
  ('fd96d000-0000-4000-8000-000000000001', 'fd96b000-0000-4000-8000-00000000000a', '{"ar": "كشري"}', true),
  ('fd96d000-0000-4000-8000-000000000002', 'fd96b000-0000-4000-8000-00000000000a', '{"ar": "مياه"}', false);
insert into item_variants (id, item_id, label, price) values
  ('fd96e000-0000-4000-8000-000000000001', 'fd96d000-0000-4000-8000-000000000001', '{}', 5000),
  ('fd96e000-0000-4000-8000-000000000002', 'fd96d000-0000-4000-8000-000000000002', '{}', 500);

create or replace function t_fails_096(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_fails_096(text) to authenticated;

create temp table o96 (label text primary key, id uuid);
grant all on o96 to authenticated;

-- the customer places both: the bottle needs nothing, the dish needs the kitchen
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd960000-0000-4000-8000-000000000001"}', false);
insert into o96 select 'sealed', place_order('fd96a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fd96e000-0000-4000-8000-000000000002", "quantity": 1}]'::jsonb);
insert into o96 select 'cooked', place_order('fd96a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fd96e000-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
reset role;

-- ===== the rider's list =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd960000-0000-4000-8000-000000000002"}', false);
select t_assert((select status_code from order_parts where order_id = (select id from o96 where label = 'sealed')) = 'accepted',
  'the bottle order was accepted at placement');
select t_assert(exists (
  select 1 from jsonb_array_elements(rider_pool() -> 'orders') e
   where e ->> 'order_id' = (select id::text from o96 where label = 'sealed')),
  'the rider sees it at placement, without waiting for a ready');
select t_assert(not exists (
  select 1 from jsonb_array_elements(rider_pool() -> 'orders') e
   where e ->> 'order_id' = (select id::text from o96 where label = 'cooked')),
  'the dish order is not there: its vendor has not accepted it');

-- the policy lets the rider select that part, which is what the claim updates
select t_assert((select count(*) from order_parts
                  where order_id = (select id from o96 where label = 'sealed')) = 1,
  'the pool policy shows the rider the accepted part');

-- the claim takes it
select rider_claim((select id from o96 where label = 'sealed'));
select t_assert((select rider_id from order_parts
                  where order_id = (select id from o96 where label = 'sealed'))
                = 'fd960000-0000-4000-8000-000000000002',
  'the claim assigns the rider to an accepted part');
select t_assert(exists (select 1 from dispatch_offers
                         where rider_id = 'fd960000-0000-4000-8000-000000000002'
                           and answer = 'accepted'),
  'and leaves the offer row admin_assign_rider leaves');
select t_assert(not exists (
  select 1 from jsonb_array_elements(rider_pool() -> 'orders') e
   where e ->> 'order_id' = (select id::text from o96 where label = 'sealed')),
  'and it leaves the pool');

-- F1: and he can carry it away without the vendor tapping ready (0123)
select rider_order_action((select id from order_parts
                            where order_id = (select id from o96 where label = 'sealed')),
                          'picked_up');
select t_assert((select status_code from order_parts
                  where order_id = (select id from o96 where label = 'sealed')) = 'picked_up',
  'a part with nothing to prepare is collected straight from accepted');
reset role;

-- ===== a ready part still reaches the pool, and a taken one is not claimable =====
update order_parts set status_code = 'ready', ready_at = now()
 where order_id = (select id from o96 where label = 'cooked');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd960000-0000-4000-8000-000000000002"}', false);
select t_assert(exists (
  select 1 from jsonb_array_elements(rider_pool() -> 'orders') e
   where e ->> 'order_id' = (select id::text from o96 where label = 'cooked')),
  'a part that needed preparation appears when the vendor marks it ready');
reset role;

-- F1, the other side: a part that needs preparation is refused the same move.
-- The rider is on the bag and the part sits at accepted, which is where a vendor
-- accept leaves it, so the refusal is the rule and not a missing assignment.
update order_parts set status_code = 'accepted',
                       rider_id = 'fd960000-0000-4000-8000-000000000002'
 where order_id = (select id from o96 where label = 'cooked');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd960000-0000-4000-8000-000000000002"}', false);
select t_assert(t_fails_096($q$select rider_order_action((select id from order_parts
                                                          where order_id = (select id from o96 where label = 'cooked')),
                                                        'picked_up')$q$) = 'rider_order:wrong_step',
  'a part that needs preparation cannot be collected from accepted');
reset role;
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'multi_vendor_cart_enabled';
rollback;
