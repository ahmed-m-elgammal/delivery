-- 0196: the customer who collects a pickup is told it was collected.
--
-- derive_order_status answers 'delivered' for a collected pickup (0026:23-24),
-- and the notification looked its text key up in the pickup flow, found no
-- 'delivered' step there, and fell back to the delivered words. The push said
-- something that did not happen; the app already has the words for 'collected'.
--
-- Self-contained: ids use the fe19 prefix, and it rolls back.

reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- the pickup step is on, so a missing push here would be a real failure
update status_steps set notifies = true where flow_code = 'pickup';

insert into auth.users (id) values
  ('fe190000-0000-4000-8000-000000000001'),
  ('fe190000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name) values
  ('fe190000-0000-4000-8000-000000000001', 'google', true, 'Customer 196'),
  ('fe190000-0000-4000-8000-000000000002', 'google', true, 'Staff 196');
insert into user_roles (user_id, role, status) values
  ('fe190000-0000-4000-8000-000000000002', 'vendor_staff', 'approved');
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fe19b000-0000-4000-8000-00000000000a', 'restaurant', 'cp196-a', '{"en": "A"}', 'active', 'platform_riders'),
  ('fe19b000-0000-4000-8000-00000000000b', 'restaurant', 'cp196-b', '{"en": "B"}', 'active', 'platform_riders');
insert into vendor_staff (vendor_id, user_id) values
  ('fe19b000-0000-4000-8000-00000000000a', 'fe190000-0000-4000-8000-000000000002'),
  ('fe19b000-0000-4000-8000-00000000000b', 'fe190000-0000-4000-8000-000000000002');

-- one pickup order, its bag packed and waiting at the counter
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fe193000-0000-4000-8000-000000000001', 'fe190000-0000-4000-8000-000000000001', 6000, 0, 6000);
insert into order_parts (id, order_id, vendor_id, fulfilment, delivery_mode, flow_code,
                         status_code, items_total, prep_time_min, needs_preparation) values
  ('fe194000-0000-4000-8000-000000000001', 'fe193000-0000-4000-8000-000000000001',
   'fe19b000-0000-4000-8000-00000000000a', 'pickup', null, 'pickup',
   'ready_for_pickup', 6000, 20, true);

-- the customer walks in and takes it
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fe193000-0000-4000-8000-000000000001', 'fe194000-0000-4000-8000-000000000001',
   'collected', 'vendor_staff');

select t_assert((select derived_status from orders
                  where id = 'fe193000-0000-4000-8000-000000000001') = 'delivered',
  'the order level still reads delivered, which is what the figures count');

select t_assert(exists (select 1 from notifications
                         where order_id = 'fe193000-0000-4000-8000-000000000001'
                           and status_code = 'collected'
                           and text_key = 'status.collected'
                           and type <> 'vendor_new_order'),
  'a collected pickup is pushed as collected, with the pickup step''s own key');
select t_assert(not exists (select 1 from notifications
                             where order_id = 'fe193000-0000-4000-8000-000000000001'
                               and status_code = 'delivered'
                               and type <> 'vendor_new_order'),
  'and nothing says delivered');
select t_assert((select count(*) from notifications
                  where order_id = 'fe193000-0000-4000-8000-000000000001'
                  and type <> 'vendor_new_order') = 1,
  'one push for the one write that finished the order');

-- two bags, one cancelled by the shop and one collected: the order still reads
-- delivered (0026:29-32), and the words say what the customer did
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fe193000-0000-4000-8000-000000000002', 'fe190000-0000-4000-8000-000000000001', 6000, 0, 6000);
insert into order_parts (id, order_id, vendor_id, fulfilment, delivery_mode, flow_code,
                         status_code, items_total, prep_time_min, needs_preparation) values
  ('fe194000-0000-4000-8000-000000000002', 'fe193000-0000-4000-8000-000000000002',
   'fe19b000-0000-4000-8000-00000000000a', 'pickup', null, 'pickup',
   'ready_for_pickup', 2000, 20, true),
  ('fe194000-0000-4000-8000-000000000003', 'fe193000-0000-4000-8000-000000000002',
   'fe19b000-0000-4000-8000-00000000000b', 'pickup', null, 'pickup',
   'ready_for_pickup', 4000, 20, true);
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fe193000-0000-4000-8000-000000000002', 'fe194000-0000-4000-8000-000000000003',
   'cancelled', 'admin'),
  ('fe193000-0000-4000-8000-000000000002', 'fe194000-0000-4000-8000-000000000002',
   'collected', 'vendor_staff');
select t_assert((select derived_status from orders
                  where id = 'fe193000-0000-4000-8000-000000000002') = 'delivered',
  'a bag collected beside a bag cancelled still reads delivered at the order level');
select t_assert(exists (select 1 from notifications
                         where order_id = 'fe193000-0000-4000-8000-000000000002'
                           and status_code = 'collected'
                           and type <> 'vendor_new_order'),
  'and the words say collected, not cancelled and not delivered');

-- the switch is still the switch: a collected step Ali turns off stays silent
update status_steps set notifies = false where flow_code = 'pickup' and code = 'collected';
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fe193000-0000-4000-8000-000000000003', 'fe190000-0000-4000-8000-000000000001', 6000, 0, 6000);
insert into order_parts (id, order_id, vendor_id, fulfilment, delivery_mode, flow_code,
                         status_code, items_total, prep_time_min, needs_preparation) values
  ('fe194000-0000-4000-8000-000000000004', 'fe193000-0000-4000-8000-000000000003',
   'fe19b000-0000-4000-8000-00000000000a', 'pickup', null, 'pickup',
   'ready_for_pickup', 6000, 20, true);
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fe193000-0000-4000-8000-000000000003', 'fe194000-0000-4000-8000-000000000004',
   'collected', 'vendor_staff');
select t_assert(not exists (select 1 from notifications
                             where order_id = 'fe193000-0000-4000-8000-000000000003'
                             and type <> 'vendor_new_order'),
  'a step switched off in status_steps writes nothing');

rollback;
