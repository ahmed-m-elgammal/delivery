-- 0162: the customer hears about a bag that arrived while the order runs.
--
-- The derived status is the earliest step among the bags still moving, and a
-- delivered bag leaves that set, so a two-bag order whose first bag landed read
-- "preparing" and wrote no notification (0047 fired on derived_status only).
-- The order row now carries parts_delivered and the same writer speaks on it.
--
-- The guard these assertions exist for: one push per write, never two. A write
-- that both delivers a bag and finishes the order - the last bag of a two-bag
-- order, or a one-bag order - is announced by the status push alone.
--
-- Self-contained: ids use the fe12 prefix, and it rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- The project's own dashboard can switch a step off (status_steps.notifies, set
-- by Ali), and this file counts the rows each write produces. It turns every
-- delivery_platform step on for its own transaction, and the rollback puts them
-- back.
update status_steps set notifies = true where flow_code = 'delivery_platform';

insert into auth.users (id) values
  ('fe120000-0000-4000-8000-000000000001'),
  ('fe120000-0000-4000-8000-000000000002'),
  ('fe120000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name) values
  ('fe120000-0000-4000-8000-000000000001', 'google', true, 'Customer 162'),
  ('fe120000-0000-4000-8000-000000000002', 'google', true, 'Rider 162'),
  ('fe120000-0000-4000-8000-000000000003', 'google', true, 'Staff 162');
insert into user_roles (user_id, role, status) values
  ('fe120000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fe120000-0000-4000-8000-000000000003', 'vendor_staff', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fe120000-0000-4000-8000-000000000002', true, null);
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fe12b000-0000-4000-8000-00000000000a', 'market', 'pd162-a', '{"en": "A"}', 'active', 'platform_riders'),
  ('fe12b000-0000-4000-8000-00000000000b', 'market', 'pd162-b', '{"en": "B"}', 'active', 'platform_riders');
insert into vendor_staff (vendor_id, user_id) values
  ('fe12b000-0000-4000-8000-00000000000a', 'fe120000-0000-4000-8000-000000000003'),
  ('fe12b000-0000-4000-8000-00000000000b', 'fe120000-0000-4000-8000-000000000003');

-- order 1: one bag. order 2: two bags, both moving. order 3: two bags, one
-- already cancelled by hand.
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fe123000-0000-4000-8000-000000000001', 'fe120000-0000-4000-8000-000000000001', 6000, 2500, 8500),
  ('fe123000-0000-4000-8000-000000000002', 'fe120000-0000-4000-8000-000000000001', 6000, 2500, 8500),
  ('fe123000-0000-4000-8000-000000000003', 'fe120000-0000-4000-8000-000000000001', 6000, 2500, 8500);
insert into order_parts (id, order_id, vendor_id, delivery_mode, flow_code, items_total,
                         commission_pct, prep_time_min, needs_preparation) values
  ('fe124000-0000-4000-8000-000000000001', 'fe123000-0000-4000-8000-000000000001',
   'fe12b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 6000, 20, 20, true),
  ('fe124000-0000-4000-8000-000000000002', 'fe123000-0000-4000-8000-000000000002',
   'fe12b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 1000, 20, 20, false),
  ('fe124000-0000-4000-8000-000000000003', 'fe123000-0000-4000-8000-000000000002',
   'fe12b000-0000-4000-8000-00000000000b', 'platform_riders', 'delivery_platform', 5000, 20, 20, true),
  ('fe124000-0000-4000-8000-000000000004', 'fe123000-0000-4000-8000-000000000003',
   'fe12b000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 1000, 20, 20, false),
  ('fe124000-0000-4000-8000-000000000005', 'fe123000-0000-4000-8000-000000000003',
   'fe12b000-0000-4000-8000-00000000000b', 'platform_riders', 'delivery_platform', 5000, 20, 20, true);

select t_assert((select parts_delivered from orders
                  where id = 'fe123000-0000-4000-8000-000000000001') = 0,
  'a fresh order has nothing delivered');

-- the count is the one derive_order_status uses: terminal normal steps only
update order_parts set status_code = 'cancelled'
 where id = 'fe124000-0000-4000-8000-000000000004';
select t_assert(order_parts_delivered('fe123000-0000-4000-8000-000000000003') = 0,
  'a cancelled bag is not a bag that arrived');

-- ===== one bag: every step is one push, and the delivery is not two =====
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fe123000-0000-4000-8000-000000000001', 'fe124000-0000-4000-8000-000000000001', 'accepted', 'vendor_staff'),
  ('fe123000-0000-4000-8000-000000000001', 'fe124000-0000-4000-8000-000000000001', 'preparing', 'vendor_staff'),
  ('fe123000-0000-4000-8000-000000000001', 'fe124000-0000-4000-8000-000000000001', 'ready', 'vendor_staff'),
  ('fe123000-0000-4000-8000-000000000001', 'fe124000-0000-4000-8000-000000000001', 'picked_up', 'rider'),
  ('fe123000-0000-4000-8000-000000000001', 'fe124000-0000-4000-8000-000000000001', 'on_the_way', 'rider');
select t_assert((select count(*) from notifications
                  where order_id = 'fe123000-0000-4000-8000-000000000001'
                  and type <> 'vendor_new_order') = 5,
  'five steps, five rows');
select t_assert((select parts_delivered from orders
                  where id = 'fe123000-0000-4000-8000-000000000001') = 0,
  'nothing delivered while the bag is on the way');

insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fe123000-0000-4000-8000-000000000001', 'fe124000-0000-4000-8000-000000000001', 'delivered', 'rider');
select t_assert((select parts_delivered from orders
                  where id = 'fe123000-0000-4000-8000-000000000001') = 1,
  'the bag counts as delivered');
select t_assert((select count(*) from notifications
                  where order_id = 'fe123000-0000-4000-8000-000000000001'
                  and type <> 'vendor_new_order') = 6,
  'the delivery write is one row, not two: the status push speaks for it');
select t_assert((select count(*) from notifications
                  where order_id = 'fe123000-0000-4000-8000-000000000001'
                    and status_code = 'delivered'
                    and type <> 'vendor_new_order') = 1,
  'and that row is the delivered one');
select t_assert(not exists (select 1 from notifications
                             where order_id = 'fe123000-0000-4000-8000-000000000001'
                               and status_code = 'part_delivered'
                               and type <> 'vendor_new_order'),
  'a one-bag order never says "part of the order has arrived"');

-- ===== two bags: the first bag landing is the new push =====
-- the second bag is accepted and stays there while the first one runs
update order_parts set status_code = 'accepted'
 where id = 'fe124000-0000-4000-8000-000000000003';
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fe123000-0000-4000-8000-000000000002', 'fe124000-0000-4000-8000-000000000002', 'accepted', 'vendor_staff'),
  ('fe123000-0000-4000-8000-000000000002', 'fe124000-0000-4000-8000-000000000002', 'preparing', 'vendor_staff'),
  ('fe123000-0000-4000-8000-000000000002', 'fe124000-0000-4000-8000-000000000002', 'ready', 'vendor_staff'),
  ('fe123000-0000-4000-8000-000000000002', 'fe124000-0000-4000-8000-000000000002', 'picked_up', 'rider'),
  ('fe123000-0000-4000-8000-000000000002', 'fe124000-0000-4000-8000-000000000002', 'on_the_way', 'rider');
select t_assert((select derived_status from orders
                  where id = 'fe123000-0000-4000-8000-000000000002') = 'accepted',
  'the order still reads as the bag that has not started: accepted');
select t_assert((select count(*) from notifications
                  where order_id = 'fe123000-0000-4000-8000-000000000002'
                  and type <> 'vendor_new_order') = 1,
  'so only the accept was announced: the other steps moved no order status');

insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fe123000-0000-4000-8000-000000000002', 'fe124000-0000-4000-8000-000000000002', 'delivered', 'rider');
select t_assert((select parts_delivered from orders
                  where id = 'fe123000-0000-4000-8000-000000000002') = 1,
  'the first bag is counted');
select t_assert((select derived_status from orders
                  where id = 'fe123000-0000-4000-8000-000000000002') = 'accepted',
  'and the order status did not move, which is the whole gap');
select t_assert((select count(*) from notifications
                  where order_id = 'fe123000-0000-4000-8000-000000000002'
                  and type <> 'vendor_new_order') = 2,
  'the customer is told once that a bag arrived');
select t_assert((select status_code || '|' || text_key || '|' || type || '|' || delivery_state
                   from notifications
                  where order_id = 'fe123000-0000-4000-8000-000000000002'
                    and status_code = 'part_delivered'
                    and type <> 'vendor_new_order')
                = 'part_delivered|status.part_delivered|order_status|pending',
  'with the code and the localization key the app and the sender read');

-- ===== the last bag: one push, and it is the status push =====
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fe123000-0000-4000-8000-000000000002', 'fe124000-0000-4000-8000-000000000003', 'preparing', 'vendor_staff'),
  ('fe123000-0000-4000-8000-000000000002', 'fe124000-0000-4000-8000-000000000003', 'ready', 'vendor_staff'),
  ('fe123000-0000-4000-8000-000000000002', 'fe124000-0000-4000-8000-000000000003', 'picked_up', 'rider'),
  ('fe123000-0000-4000-8000-000000000002', 'fe124000-0000-4000-8000-000000000003', 'on_the_way', 'rider');
select t_assert((select count(*) from notifications
                  where order_id = 'fe123000-0000-4000-8000-000000000002'
                  and type <> 'vendor_new_order') = 6,
  'the second bag speaks as it moves: four steps, four rows');

insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fe123000-0000-4000-8000-000000000002', 'fe124000-0000-4000-8000-000000000003', 'delivered', 'rider');
select t_assert((select derived_status from orders
                  where id = 'fe123000-0000-4000-8000-000000000002') = 'delivered',
  'both bags delivered, so the order is delivered');
select t_assert((select parts_delivered from orders
                  where id = 'fe123000-0000-4000-8000-000000000002') = 2,
  'and both bags are counted');
select t_assert((select count(*) from notifications
                  where order_id = 'fe123000-0000-4000-8000-000000000002'
                  and type <> 'vendor_new_order') = 7,
  'the write that finishes the order is one row, not two');
select t_assert((select count(*) from notifications
                  where order_id = 'fe123000-0000-4000-8000-000000000002'
                    and status_code = 'part_delivered'
                    and type <> 'vendor_new_order') = 1,
  'the part-delivered row is the first bag only');
select t_assert((select count(*) from notifications
                  where order_id = 'fe123000-0000-4000-8000-000000000002'
                    and status_code = 'delivered'
                    and type <> 'vendor_new_order') = 1,
  'and the last bag is announced as the delivered order');

-- ===== a cancelled bag does not count, and does not silence the other =====
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('fe123000-0000-4000-8000-000000000003', 'fe124000-0000-4000-8000-000000000005', 'accepted', 'vendor_staff'),
  ('fe123000-0000-4000-8000-000000000003', 'fe124000-0000-4000-8000-000000000005', 'delivered', 'rider');
select t_assert((select parts_delivered from orders
                  where id = 'fe123000-0000-4000-8000-000000000003') = 1,
  'the one bag that arrived counts; the cancelled one does not');
select t_assert(order_parts_delivered('fe123000-0000-4000-8000-000000000003')
                = (select parts_delivered from orders
                    where id = 'fe123000-0000-4000-8000-000000000003'),
  'and the helper and the stored column agree');
select t_assert(not exists (select 1 from notifications
                             where order_id = 'fe123000-0000-4000-8000-000000000003'
                               and status_code = 'part_delivered'
                               and type <> 'vendor_new_order'),
  'a write that also finishes the order still sends the status push alone');

rollback;
