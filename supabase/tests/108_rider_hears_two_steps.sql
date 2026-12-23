-- 0149: a rider hears the two steps that need him to move, and no more.
-- Self-contained on the fd9e prefix, rolls back, creates no temp tables.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '5' where key = 'cancel_window_min';
update settings set value = 'false' where key = 'multi_vendor_cart_enabled';

insert into auth.users (id) values
  ('fd9e0000-0000-4000-8000-000000000001'),
  ('fd9e0000-0000-4000-8000-000000000002'),
  ('fd9e0000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete) values
  ('fd9e0000-0000-4000-8000-000000000001', 'google', true),
  ('fd9e0000-0000-4000-8000-000000000002', 'google', true),
  ('fd9e0000-0000-4000-8000-000000000003', 'google', true);
insert into user_roles (user_id, role, status) values
  ('fd9e0000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fd9e0000-0000-4000-8000-000000000003', 'vendor_staff', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fd9e0000-0000-4000-8000-000000000002', true, null);
insert into addresses (id, user_id, line, phone, location) values
  ('fd9ea000-0000-4000-8000-000000000001', 'fd9e0000-0000-4000-8000-000000000001',
   'A street', '01096000001', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fd9eb000-0000-4000-8000-00000000000a', 'market', 'fd9e-a', '{"en": "A"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fd9ec000-0000-4000-8000-00000000000a', 'fd9eb000-0000-4000-8000-00000000000a',
   'main', 'Near St', array['0229600000'], ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fd9ec000-0000-4000-8000-00000000000a', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into vendor_staff (vendor_id, user_id) values
  ('fd9eb000-0000-4000-8000-00000000000a', 'fd9e0000-0000-4000-8000-000000000003');
insert into items (id, vendor_id, name, needs_preparation) values
  ('fd9ed000-0000-4000-8000-000000000001', 'fd9eb000-0000-4000-8000-00000000000a', '{"ar": "أ"}', true);
insert into item_variants (id, item_id, label, price) values
  ('fd9ee000-0000-4000-8000-000000000001', 'fd9ed000-0000-4000-8000-000000000001', '{}', 5000);

create temp table o108 (label text primary key, id uuid, part uuid);
grant all on o108 to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd9e0000-0000-4000-8000-000000000001"}', false);
insert into o108 (label, id) select 'one', place_order('fd9ea000-0000-4000-8000-000000000001',
  '[{"variant_id": "fd9ee000-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
reset role;
update o108 set part = (select p.id from order_parts p where p.order_id = o108.id);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd9e0000-0000-4000-8000-000000000003"}', false);
select vendor_order_action((select part from o108 where label = 'one'), 'accept');
reset role;

select t_assert((select count(*) from notifications
                  where user_id = 'fd9e0000-0000-4000-8000-000000000002') = 0,
  'an order waiting for a rider tells him nothing');

update order_parts set rider_id = 'fd9e0000-0000-4000-8000-000000000002'
 where id = (select part from o108 where label = 'one');
select t_assert((select count(*) from notifications
                  where user_id = 'fd9e0000-0000-4000-8000-000000000002'
                    and type = 'rider_assigned'
                    and text_key = 'status.rider_assigned'
                    and order_id = (select id from o108 where label = 'one')) = 1,
  'the assignment reaches the rider, with a key and no words (0149)');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd9e0000-0000-4000-8000-000000000003"}', false);
select vendor_order_action((select part from o108 where label = 'one'), 'ready');
reset role;
select t_assert((select count(*) from notifications
                  where user_id = 'fd9e0000-0000-4000-8000-000000000002'
                    and type = 'rider_ready'
                    and text_key = 'status.rider_ready') = 1,
  'the ready bag reaches the rider too, and only once');
select t_assert((select count(*) from notifications
                  where user_id = 'fd9e0000-0000-4000-8000-000000000002') = 2,
  'two pushes on this order, and no third');

insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, delivery_mode, flow_code)
values ('fd9ef000-0000-4000-8000-000000000001', (select id from o108 where label = 'one'),
        'fd9eb000-0000-4000-8000-00000000000a', 'fd9ec000-0000-4000-8000-00000000000a',
        'delivery', 'platform_riders', 'delivery_platform');
update order_parts set rider_id = 'fd9e0000-0000-4000-8000-000000000002'
 where id = 'fd9ef000-0000-4000-8000-000000000001';
select t_assert((select count(*) from notifications
                  where user_id = 'fd9e0000-0000-4000-8000-000000000002'
                    and type = 'rider_assigned') = 1,
  'a bag joining the rider who already carries the order is not a second assignment');
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'multi_vendor_cart_enabled';
rollback;
