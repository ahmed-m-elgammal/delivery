-- 0147: a vendor may reject a part the system accepted, up to the moment a
-- rider is assigned to the order. Runs as the authenticated role. Rolls back,
-- creates no temp tables. Ids use the fd96 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '5' where key = 'cancel_window_min';
update settings set value = 'false' where key = 'multi_vendor_cart_enabled';

insert into auth.users (id) values
  ('fd960000-0000-4000-8000-000000000001'),
  ('fd960000-0000-4000-8000-000000000002'),
  ('fd960000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, is_flagged) values
  ('fd960000-0000-4000-8000-000000000001', 'google', true, false), -- customer
  ('fd960000-0000-4000-8000-000000000002', 'google', true, false), -- vendor staff
  ('fd960000-0000-4000-8000-000000000003', 'google', true, false); -- rider
insert into user_roles (user_id, role, status) values
  ('fd960000-0000-4000-8000-000000000002', 'vendor_staff', 'approved'),
  ('fd960000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into addresses (id, user_id, line, phone, location) values
  ('fd96a000-0000-4000-8000-000000000001', 'fd960000-0000-4000-8000-000000000001',
   'A street', '01000000001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));
-- one vendor on platform riders, one on its own riders
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fd96b000-0000-4000-8000-00000000000a', 'market', 'ap96-a', '{"en": "A"}', 'active', 'platform_riders'),
  ('fd96b000-0000-4000-8000-00000000000b', 'market', 'ap96-b', '{"en": "B"}', 'active', 'own_riders');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('fd96c000-0000-4000-8000-00000000000a', 'fd96b000-0000-4000-8000-00000000000a', 'main', 20),
  ('fd96c000-0000-4000-8000-00000000000b', 'fd96b000-0000-4000-8000-00000000000b', 'main', 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fd96c000-0000-4000-8000-00000000000a', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fd96c000-0000-4000-8000-00000000000b', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into vendor_staff (vendor_id, user_id) values
  ('fd96b000-0000-4000-8000-00000000000a', 'fd960000-0000-4000-8000-000000000002'),
  ('fd96b000-0000-4000-8000-00000000000b', 'fd960000-0000-4000-8000-000000000002');
-- one dish the kitchen makes, one sealed bottle, at each vendor
insert into items (id, vendor_id, name, needs_preparation) values
  ('fd96d000-0000-4000-8000-000000000001', 'fd96b000-0000-4000-8000-00000000000a', '{"ar": "كشري"}', true),
  ('fd96d000-0000-4000-8000-000000000002', 'fd96b000-0000-4000-8000-00000000000a', '{"ar": "مياه"}', false),
  ('fd96d000-0000-4000-8000-000000000011', 'fd96b000-0000-4000-8000-00000000000b', '{"ar": "كشري"}', true);
insert into item_variants (id, item_id, label, price) values
  ('fd96e000-0000-4000-8000-000000000001', 'fd96d000-0000-4000-8000-000000000001', '{}', 5000),
  ('fd96e000-0000-4000-8000-000000000002', 'fd96d000-0000-4000-8000-000000000002', '{}', 500),
  ('fd96e000-0000-4000-8000-000000000011', 'fd96d000-0000-4000-8000-000000000011', '{}', 5000);

create or replace function t_po_106(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_po_106(text) to authenticated;

create temp table o106 (label text primary key, id uuid);
grant all on o106 to authenticated;

-- the four orders: a sealed one the system accepts, a cooked one the vendor
-- accepts, one the system accepts that then gets a rider, and an own-rider one
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd960000-0000-4000-8000-000000000001"}', false);
insert into o106 select 'sealed', place_order('fd96a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fd96e000-0000-4000-8000-000000000002", "quantity": 1}]'::jsonb);
insert into o106 select 'cooked', place_order('fd96a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fd96e000-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
insert into o106 select 'sealed_rider', place_order('fd96a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fd96e000-0000-4000-8000-000000000002", "quantity": 1}]'::jsonb);
insert into o106 select 'own', place_order('fd96a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fd96e000-0000-4000-8000-000000000011", "quantity": 1}]'::jsonb);
reset role;

select t_assert((select status_code from order_parts where order_id = (select id from o106 where label = 'sealed')) = 'accepted',
  'the sealed part starts where the system left it: accepted');

-- 1. the system accepted it, nobody is assigned, the vendor rejects it
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd960000-0000-4000-8000-000000000002"}', false);
select t_assert(t_po_106($q$select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o106 where label = 'sealed')), 'reject')$q$) = 'ok',
  'a vendor may reject a part the system accepted, before a rider is assigned (0147)');
select t_assert((select status_code from order_parts where order_id = (select id from o106 where label = 'sealed')) = 'rejected',
  'the part is rejected');
select t_assert((select derived_status from orders where id = (select id from o106 where label = 'sealed')) = 'cancelled',
  'the order reads cancelled to everyone who derives its status');
select t_assert((select count(*) from notifications
                  where order_id = (select id from o106 where label = 'sealed')
                    and user_id = 'fd960000-0000-4000-8000-000000000001'
                    and status_code = 'cancelled') >= 1,
  'the customer is told, through the same status notification every cancel writes');
select t_assert((select count(*) from order_events
                  where order_id = (select id from o106 where label = 'sealed')
                    and status_code = 'rejected'
                    and actor_id = 'fd960000-0000-4000-8000-000000000002'
                    and actor_role = 'vendor_staff') = 1,
  'the rejection names the vendor staff who took it');
reset role;

-- 2. a cooked part: accepted by the vendor, then rejected before a rider
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd960000-0000-4000-8000-000000000002"}', false);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o106 where label = 'cooked')), 'accept');
select t_assert((select status_code from order_parts where order_id = (select id from o106 where label = 'cooked')) = 'preparing',
  'the cooked part is where accept leaves it: preparing');
select t_assert(t_po_106($q$select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o106 where label = 'cooked')), 'reject')$q$) = 'ok',
  'a part the vendor is preparing may still be rejected while no rider has it');
select t_assert((select status_code from order_parts where order_id = (select id from o106 where label = 'cooked')) = 'rejected',
  'the prepared part is rejected');
reset role;

-- 3. the same shape, but a rider is on the order: the window has closed
reset role;
update order_parts set rider_id = 'fd960000-0000-4000-8000-000000000003'
 where order_id = (select id from o106 where label = 'sealed_rider');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd960000-0000-4000-8000-000000000002"}', false);
select t_assert(t_po_106($q$select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o106 where label = 'sealed_rider')), 'reject')$q$)
  = 'vendor_order:rider_assigned',
  'a rider on the order closes the vendor''s reject window');
select t_assert((select status_code from order_parts where order_id = (select id from o106 where label = 'sealed_rider')) = 'accepted',
  'and the part did not move');
reset role;

-- 4. accept is untouched: a part past placed still cannot be accepted
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd960000-0000-4000-8000-000000000002"}', false);
select t_assert(t_po_106($q$select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o106 where label = 'sealed_rider')), 'accept')$q$)
  = 'vendor_order:not_new', 'accept on an accepted part is still not_new');
reset role;

-- 5. an own-rider part: picked up is the boundary, so no rejection after it
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd960000-0000-4000-8000-000000000002"}', false);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o106 where label = 'own')), 'accept');
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o106 where label = 'own')), 'ready');
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o106 where label = 'own')), 'picked_up');
select t_assert((select status_code from order_parts where order_id = (select id from o106 where label = 'own')) = 'picked_up',
  'the own-rider part is with the vendor''s rider');
select t_assert(t_po_106($q$select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o106 where label = 'own')), 'reject')$q$)
  = 'vendor_order:not_new', 'a bag already with the rider cannot be rejected');
rollback;
