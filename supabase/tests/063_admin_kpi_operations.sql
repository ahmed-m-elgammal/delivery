-- 0069: the operations KPIs. One small set of orders with chosen event times
-- proves the durations and the late shares, the vendor quality counts, the
-- refusal money (the fee once per order), the dispatch gap and the stuck list.
-- A held order stays out of every figure and shows in the held count. Rolls
-- back. Ids use the fe63 prefix. Needs 0068 (admin_kpi_range) applied first.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

create function t063_at(p_days int, p_hm text) returns timestamptz
language sql stable as $$
  select ((date_trunc('day', now() at time zone 'Africa/Cairo')
           - make_interval(days => p_days) + p_hm::interval) at time zone 'Africa/Cairo')
$$;

create function t063_ev(p_part uuid, p_order uuid, p_status text, p_at timestamptz,
                        p_role text default null) returns void
language sql as $$
  insert into order_events (order_id, part_id, status_code, actor_role, at)
  select p_order, p_part, p_status,
         coalesce(p_role, (select s.set_by_roles[1] from order_parts p
                             join status_steps s
                               on s.flow_code = p.flow_code and s.code = p_status
                            where p.id = p_part), 'system'),
         p_at
$$;

create function t063_err(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $$;
grant execute on function t063_err(text) to authenticated;

-- the thresholds these reads use, so the assertions do not ride on the seeds
insert into settings (key, value) values
  ('late_accept_min', '5'), ('late_delivery_min', '20'), ('late_prep_grace_min', '5'),
  ('vendor_alert_min', '2'), ('stuck_placed_min', '2'), ('stuck_ready_min', '15'),
  ('stuck_assigned_min', '20')
on conflict (key) do update set value = excluded.value;

insert into auth.users (id) values
  ('fe630000-0000-4000-8000-000000000001'), ('fe630000-0000-4000-8000-000000000002'),
  ('fe630000-0000-4000-8000-000000000003'), ('fe630000-0000-4000-8000-000000000004'),
  ('fe630000-0000-4000-8000-000000000005');
insert into users (id, auth_provider, profile_complete, display_name, email) values
  ('fe630000-0000-4000-8000-000000000001', 'google', true, 'Admin 63', 'admin63@test.example'),
  ('fe630000-0000-4000-8000-000000000002', 'google', true, 'Customer 63a', 'cust63a@test.example'),
  ('fe630000-0000-4000-8000-000000000003', 'google', true, 'Customer 63b', 'cust63b@test.example'),
  ('fe630000-0000-4000-8000-000000000004', 'google', true, 'Rider 63a', 'rider63a@test.example'),
  ('fe630000-0000-4000-8000-000000000005', 'google', true, 'Rider 63b', 'rider63b@test.example');
insert into user_roles (user_id, role, status) values
  ('fe630000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fe631000-0000-4000-8000-00000000000a', 'restaurant', 'kp63-a', '{"ar": "أ", "en": "Alpha"}', 'active'),
  ('fe631000-0000-4000-8000-00000000000b', 'restaurant', 'kp63-b', '{"ar": "ب", "en": "Beta"}', 'active'),
  ('fe631000-0000-4000-8000-00000000000c', 'restaurant', 'kp63-c', '{"ar": "ج", "en": "Gamma"}', 'active');

-- orders: 01-08 the delivered and quality parts, 09-16 the live ones,
-- 17-19 the refusals
-- what the shared database already holds, so the counts below are this test's
select set_config('request.jwt.claims', '{"sub":"fe630000-0000-4000-8000-000000000001"}', false);
create temp table t063_base as
  select (admin_ops_timing('7d')->'overall'->>'delivered')::int as delivered,
         (admin_vendor_quality('7d')->>'held')::int as held,
         admin_ops_timing('7d')->'by_day' as by_day;

insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable,
                    placed_at, needs_confirmation_call) values
  ('fe633000-0000-4000-8000-000000000001', 'fe630000-0000-4000-8000-000000000002', 10000, 2500, 12500, t063_at(2, '22:00'), false),
  ('fe633000-0000-4000-8000-000000000002', 'fe630000-0000-4000-8000-000000000002', 5000, 2000, 7000, t063_at(1, '10:00'), false),
  ('fe633000-0000-4000-8000-000000000003', 'fe630000-0000-4000-8000-000000000003', 4000, 1500, 5500, t063_at(1, '14:00'), false),
  ('fe633000-0000-4000-8000-000000000004', 'fe630000-0000-4000-8000-000000000003', 2000, 0, 2000, t063_at(1, '16:00'), false),
  ('fe633000-0000-4000-8000-000000000005', 'fe630000-0000-4000-8000-000000000002', 3000, 1000, 4000, t063_at(1, '12:00'), true),
  ('fe633000-0000-4000-8000-000000000006', 'fe630000-0000-4000-8000-000000000003', 3000, 1000, 4000, t063_at(2, '00:10'), false),
  ('fe633000-0000-4000-8000-000000000007', 'fe630000-0000-4000-8000-000000000002', 3000, 1000, 4000, t063_at(1, '09:00'), false),
  ('fe633000-0000-4000-8000-000000000008', 'fe630000-0000-4000-8000-000000000002', 4000, 1000, 5000, t063_at(1, '09:30'), false),
  ('fe633000-0000-4000-8000-000000000009', 'fe630000-0000-4000-8000-000000000002', 3000, 1000, 4000, now() - interval '60 minutes', false),
  ('fe633000-0000-4000-8000-00000000000a', 'fe630000-0000-4000-8000-000000000003', 3000, 1000, 4000, t063_at(1, '04:00'), false),
  ('fe633000-0000-4000-8000-00000000000b', 'fe630000-0000-4000-8000-000000000002', 3000, 1000, 4000, now() - interval '30 minutes', true),
  ('fe633000-0000-4000-8000-00000000000c', 'fe630000-0000-4000-8000-000000000002', 3000, 1000, 4000, now() - interval '10 minutes', false),
  ('fe633000-0000-4000-8000-00000000000d', 'fe630000-0000-4000-8000-000000000002', 3000, 1000, 4000, now() - interval '30 minutes', false),
  ('fe633000-0000-4000-8000-00000000000e', 'fe630000-0000-4000-8000-000000000002', 3000, 1000, 4000, now() - interval '25 minutes', false),
  ('fe633000-0000-4000-8000-00000000000f', 'fe630000-0000-4000-8000-000000000002', 3000, 1000, 4000, now() - interval '65 minutes', false),
  ('fe633000-0000-4000-8000-000000000010', 'fe630000-0000-4000-8000-000000000002', 3000, 1000, 4000, now() - interval '1 minute', false),
  ('fe633000-0000-4000-8000-000000000011', 'fe630000-0000-4000-8000-000000000002', 8000, 2500, 10500, t063_at(2, '13:00'), false),
  ('fe633000-0000-4000-8000-000000000012', 'fe630000-0000-4000-8000-000000000003', 5000, 1500, 6500, t063_at(1, '11:00'), false),
  ('fe633000-0000-4000-8000-000000000013', 'fe630000-0000-4000-8000-000000000002', 3000, 1000, 4000, t063_at(1, '17:00'), false,
  ('fe633000-0000-4000-8000-000000000020', 'fe630000-0000-4000-8000-000000000002', 3000, 1000, 4000, t063_at(1, '04:00'), false);

insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id,
                         commission_pct, prep_time_min, fulfilment, created_at) values
  ('fe634000-0000-4000-8000-000000000001', 'fe633000-0000-4000-8000-000000000001', 'fe631000-0000-4000-8000-00000000000a', 'delivery_platform', 10000, 'fe630000-0000-4000-8000-000000000004', 20, 90, 'delivery', t063_at(2, '22:00')),
  ('fe634000-0000-4000-8000-000000000002', 'fe633000-0000-4000-8000-000000000002', 'fe631000-0000-4000-8000-00000000000a', 'delivery_platform', 5000, 'fe630000-0000-4000-8000-000000000004', 20, 10, 'delivery', t063_at(1, '10:00')),
  ('fe634000-0000-4000-8000-000000000003', 'fe633000-0000-4000-8000-000000000003', 'fe631000-0000-4000-8000-00000000000b', 'delivery_platform', 4000, 'fe630000-0000-4000-8000-000000000005', 20, 10, 'delivery', t063_at(1, '14:00')),
  ('fe634000-0000-4000-8000-000000000004', 'fe633000-0000-4000-8000-000000000004', 'fe631000-0000-4000-8000-00000000000b', 'pickup', 2000, null, null, null, 'pickup', t063_at(1, '16:00')),
  ('fe634000-0000-4000-8000-000000000005', 'fe633000-0000-4000-8000-000000000005', 'fe631000-0000-4000-8000-00000000000a', 'delivery_platform', 3000, 'fe630000-0000-4000-8000-000000000004', 20, 20, 'delivery', t063_at(1, '12:00')),
  ('fe634000-0000-4000-8000-000000000006', 'fe633000-0000-4000-8000-000000000006', 'fe631000-0000-4000-8000-00000000000b', 'delivery_platform', 3000, 'fe630000-0000-4000-8000-000000000005', 20, 20, 'delivery', t063_at(2, '00:10')),
  ('fe634000-0000-4000-8000-000000000007', 'fe633000-0000-4000-8000-000000000007', 'fe631000-0000-4000-8000-00000000000a', 'delivery_platform', 3000, null, 20, 10, 'delivery', t063_at(1, '09:00')),
  ('fe634000-0000-4000-8000-000000000008', 'fe633000-0000-4000-8000-000000000008', 'fe631000-0000-4000-8000-00000000000a', 'delivery_platform', 4000, null, 20, 10, 'delivery', t063_at(1, '09:30')),
  ('fe634000-0000-4000-8000-000000000009', 'fe633000-0000-4000-8000-000000000009', 'fe631000-0000-4000-8000-00000000000c', 'delivery_platform', 3000, null, 20, 10, 'delivery', now() - interval '60 minutes'),
  ('fe634000-0000-4000-8000-00000000000a', 'fe633000-0000-4000-8000-00000000000a', 'fe631000-0000-4000-8000-00000000000c', 'delivery_platform', 3000, 'fe630000-0000-4000-8000-000000000004', 20, 10, 'delivery', t063_at(1, '04:00')),
  ('fe634000-0000-4000-8000-00000000000b', 'fe633000-0000-4000-8000-00000000000b', 'fe631000-0000-4000-8000-00000000000c', 'delivery_platform', 3000, null, 20, 10, 'delivery', now() - interval '30 minutes'),
  ('fe634000-0000-4000-8000-00000000000c', 'fe633000-0000-4000-8000-00000000000c', 'fe631000-0000-4000-8000-00000000000c', 'delivery_platform', 3000, null, 20, 10, 'delivery', now() - interval '10 minutes'),
  ('fe634000-0000-4000-8000-00000000000d', 'fe633000-0000-4000-8000-00000000000d', 'fe631000-0000-4000-8000-00000000000c', 'delivery_platform', 3000, null, 20, 10, 'delivery', now() - interval '30 minutes'),
  ('fe634000-0000-4000-8000-00000000000e', 'fe633000-0000-4000-8000-00000000000e', 'fe631000-0000-4000-8000-00000000000c', 'delivery_platform', 3000, 'fe630000-0000-4000-8000-000000000004', 20, 10, 'delivery', now() - interval '25 minutes'),
  ('fe634000-0000-4000-8000-00000000000f', 'fe633000-0000-4000-8000-00000000000f', 'fe631000-0000-4000-8000-00000000000c', 'delivery_platform', 3000, null, 20, 10, 'delivery', now() - interval '65 minutes'),
  ('fe634000-0000-4000-8000-000000000010', 'fe633000-0000-4000-8000-000000000010', 'fe631000-0000-4000-8000-00000000000c', 'delivery_platform', 3000, null, 20, 10, 'delivery', now() - interval '1 minute'),
  ('fe634000-0000-4000-8000-000000000011', 'fe633000-0000-4000-8000-000000000011', 'fe631000-0000-4000-8000-00000000000c', 'delivery_platform', 8000, 'fe630000-0000-4000-8000-000000000004', 20, 10, 'delivery', t063_at(2, '13:00')),
  ('fe634000-0000-4000-8000-000000000012', 'fe633000-0000-4000-8000-000000000011', 'fe631000-0000-4000-8000-00000000000c', 'delivery_platform', 2000, 'fe630000-0000-4000-8000-000000000005', 20, 10, 'delivery', t063_at(2, '13:30')),
  ('fe634000-0000-4000-8000-000000000013', 'fe633000-0000-4000-8000-000000000012', 'fe631000-0000-4000-8000-00000000000c', 'delivery_platform', 5000, 'fe630000-0000-4000-8000-000000000004', 20, 10, 'delivery', t063_at(1, '11:00')),
  ('fe634000-0000-4000-8000-000000000014', 'fe633000-0000-4000-8000-000000000013', 'fe631000-0000-4000-8000-00000000000c', 'delivery_platform', 3000, 'fe630000-0000-4000-8000-000000000005', 20, 10, 'delivery', t063_at(1, '17:00'),
  ('fe634000-0000-4000-8000-000000000015', 'fe633000-0000-4000-8000-000000000020', 'fe631000-0000-4000-8000-00000000000c', 'delivery_platform', 3000, null, 20, 10, 'delivery', t063_at(1, '04:00'));

-- part A: 90 minutes door to door, nothing late. B: slow accept, slow prep,
-- slow ride. C: clean. D: pickup. E: on a held order, must not count.
-- H: delivered at 00:30 Cairo, which is the previous UTC day.
select t063_ev('fe634000-0000-4000-8000-000000000001', 'fe633000-0000-4000-8000-000000000001', 'accepted', t063_at(2, '22:02'));
select t063_ev('fe634000-0000-4000-8000-000000000001', 'fe633000-0000-4000-8000-000000000001', 'ready', t063_at(2, '23:20'), 'vendor_staff');
select t063_ev('fe634000-0000-4000-8000-000000000001', 'fe633000-0000-4000-8000-000000000001', 'picked_up', t063_at(2, '23:25'), 'rider');
select t063_ev('fe634000-0000-4000-8000-000000000001', 'fe633000-0000-4000-8000-000000000001', 'delivered', t063_at(2, '23:30'), 'rider');
select t063_ev('fe634000-0000-4000-8000-000000000002', 'fe633000-0000-4000-8000-000000000002', 'accepted', t063_at(1, '10:08'));
select t063_ev('fe634000-0000-4000-8000-000000000002', 'fe633000-0000-4000-8000-000000000002', 'ready', t063_at(1, '10:38'), 'vendor_staff');
select t063_ev('fe634000-0000-4000-8000-000000000002', 'fe633000-0000-4000-8000-000000000002', 'picked_up', t063_at(1, '10:40'), 'rider');
select t063_ev('fe634000-0000-4000-8000-000000000002', 'fe633000-0000-4000-8000-000000000002', 'delivered', t063_at(1, '11:25'), 'rider');
select t063_ev('fe634000-0000-4000-8000-000000000003', 'fe633000-0000-4000-8000-000000000003', 'accepted', t063_at(1, '14:01'));
select t063_ev('fe634000-0000-4000-8000-000000000003', 'fe633000-0000-4000-8000-000000000003', 'ready', t063_at(1, '14:06'), 'vendor_staff');
select t063_ev('fe634000-0000-4000-8000-000000000003', 'fe633000-0000-4000-8000-000000000003', 'picked_up', t063_at(1, '14:08'), 'rider');
select t063_ev('fe634000-0000-4000-8000-000000000003', 'fe633000-0000-4000-8000-000000000003', 'delivered', t063_at(1, '14:16'), 'rider');
select t063_ev('fe634000-0000-4000-8000-000000000004', 'fe633000-0000-4000-8000-000000000004', 'accepted', t063_at(1, '16:03'));
select t063_ev('fe634000-0000-4000-8000-000000000004', 'fe633000-0000-4000-8000-000000000004', 'ready_for_pickup', t063_at(1, '16:10'), 'vendor_staff');
select t063_ev('fe634000-0000-4000-8000-000000000004', 'fe633000-0000-4000-8000-000000000004', 'collected', t063_at(1, '16:20'), 'vendor_staff');
select t063_ev('fe634000-0000-4000-8000-000000000005', 'fe633000-0000-4000-8000-000000000005', 'accepted', t063_at(1, '12:01'));
select t063_ev('fe634000-0000-4000-8000-000000000005', 'fe633000-0000-4000-8000-000000000005', 'ready', t063_at(1, '12:05'), 'vendor_staff');
select t063_ev('fe634000-0000-4000-8000-000000000005', 'fe633000-0000-4000-8000-000000000005', 'picked_up', t063_at(1, '12:06'), 'rider');
select t063_ev('fe634000-0000-4000-8000-000000000005', 'fe633000-0000-4000-8000-000000000005', 'delivered', t063_at(1, '12:12'), 'rider');
select t063_ev('fe634000-0000-4000-8000-000000000006', 'fe633000-0000-4000-8000-000000000006', 'accepted', t063_at(2, '00:12'));
select t063_ev('fe634000-0000-4000-8000-000000000006', 'fe633000-0000-4000-8000-000000000006', 'ready', t063_at(2, '00:20'), 'vendor_staff');
select t063_ev('fe634000-0000-4000-8000-000000000006', 'fe633000-0000-4000-8000-000000000006', 'picked_up', t063_at(2, '00:21'), 'rider');
select t063_ev('fe634000-0000-4000-8000-000000000006', 'fe633000-0000-4000-8000-000000000006', 'delivered', t063_at(2, '00:30'), 'rider');
select t063_ev('fe634000-0000-4000-8000-000000000007', 'fe633000-0000-4000-8000-000000000007', 'rejected', t063_at(1, '09:05'), 'vendor_staff');
select t063_ev('fe634000-0000-4000-8000-000000000008', 'fe633000-0000-4000-8000-000000000008', 'cancelled', t063_at(1, '09:35'), 'admin');
-- the live ones: one part per stuck step, one unassigned, one offered at 04:00
select t063_ev('fe634000-0000-4000-8000-00000000000a', 'fe633000-0000-4000-8000-00000000000a', 'accepted', t063_at(1, '04:01'));
select t063_ev('fe634000-0000-4000-8000-00000000000d', 'fe633000-0000-4000-8000-00000000000d', 'ready', now() - interval '25 minutes', 'vendor_staff');
-- the packed clock fixture: created 04:00, packed 04:20, accepted 04:25
select t063_ev('fe634000-0000-4000-8000-000000000015', 'fe633000-0000-4000-8000-000000000020', 'ready', t063_at(1, '04:20'), 'vendor_staff');
select t063_ev('fe634000-0000-4000-8000-00000000000e', 'fe633000-0000-4000-8000-00000000000e', 'ready', now() - interval '30 minutes', 'vendor_staff');
select t063_ev('fe634000-0000-4000-8000-00000000000f', 'fe633000-0000-4000-8000-00000000000f', 'accepted', now() - interval '60 minutes');
select t063_ev('fe634000-0000-4000-8000-00000000000f', 'fe633000-0000-4000-8000-00000000000f', 'preparing', now() - interval '55 minutes', 'vendor_staff');
insert into dispatch_offers (part_id, rider_id, offered_at, answer, answered_at) values
  ('fe634000-0000-4000-8000-00000000000a', 'fe630000-0000-4000-8000-000000000004',
   t063_at(1, '04:05'), 'accepted', t063_at(1, '04:06')),
  ('fe634000-0000-4000-8000-000000000015', 'fe630000-0000-4000-8000-000000000004',
   t063_at(1, '04:25'), 'accepted', t063_at(1, '04:26'));

insert into items (id, vendor_id, name, needs_preparation) values
  ('fe632000-0000-4000-8000-00000000000a', 'fe631000-0000-4000-8000-00000000000c',
   '{"en": "Platter"}', true);
insert into order_items (id, part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('fe635000-0000-4000-8000-000000000001', 'fe634000-0000-4000-8000-000000000011', 'fe632000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 8000, 8000),
  ('fe635000-0000-4000-8000-000000000002', 'fe634000-0000-4000-8000-000000000012', 'fe632000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 2000, 2000),
  ('fe635000-0000-4000-8000-000000000003', 'fe634000-0000-4000-8000-000000000013', 'fe632000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 5000, 5000),
  ('fe635000-0000-4000-8000-000000000004', 'fe634000-0000-4000-8000-000000000014', 'fe632000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 3000, 3000);
-- two refusals on order 11: the fee is charged once per order, the food twice
insert into refusals (id, part_id, customer_id, reason, at) values
  ('fe636000-0000-4000-8000-000000000001', 'fe634000-0000-4000-8000-000000000011', 'fe630000-0000-4000-8000-000000000002', 'no answer', t063_at(2, '14:00')),
  ('fe636000-0000-4000-8000-000000000002', 'fe634000-0000-4000-8000-000000000012', 'fe630000-0000-4000-8000-000000000002', 'no answer', t063_at(2, '15:00')),
  ('fe636000-0000-4000-8000-000000000003', 'fe634000-0000-4000-8000-000000000013', 'fe630000-0000-4000-8000-000000000003', 'no answer', t063_at(1, '12:00')),
  ('fe636000-0000-4000-8000-000000000004', 'fe634000-0000-4000-8000-000000000014', 'fe630000-0000-4000-8000-000000000002', 'no answer', t063_at(1, '18:00'));

-- nobody signed in, and a signed-in customer, are turned away by all five
set role authenticated;
select set_config('request.jwt.claims', '{}', false);
select t_assert(t063_err($q$select admin_ops_timing()$q$) = 'admin_orders:not_signed_in', 'timing: nobody is turned away');
select t_assert(t063_err($q$select admin_vendor_quality()$q$) = 'admin_orders:not_signed_in', 'quality: nobody is turned away');
select t_assert(t063_err($q$select admin_refusal_cost()$q$) = 'admin_orders:not_signed_in', 'refusal: nobody is turned away');
select t_assert(t063_err($q$select admin_dispatch_gaps()$q$) = 'admin_orders:not_signed_in', 'gaps: nobody is turned away');
select t_assert(t063_err($q$select admin_stuck_orders()$q$) = 'admin_orders:not_signed_in', 'stuck: nobody is turned away');
select set_config('request.jwt.claims', '{"sub":"fe630000-0000-4000-8000-000000000002"}', false);
select t_assert(t063_err($q$select admin_ops_timing()$q$) = 'admin_orders:not_admin', 'timing: a customer is turned away');
select t_assert(t063_err($q$select admin_vendor_quality()$q$) = 'admin_orders:not_admin', 'quality: a customer is turned away');
select t_assert(t063_err($q$select admin_refusal_cost()$q$) = 'admin_orders:not_admin', 'refusal: a customer is turned away');
select t_assert(t063_err($q$select admin_dispatch_gaps()$q$) = 'admin_orders:not_admin', 'gaps: a customer is turned away');
select t_assert(t063_err($q$select admin_stuck_orders()$q$) = 'admin_orders:not_admin', 'stuck: a customer is turned away');
select t_assert(not has_function_privilege('anon', 'admin_ops_timing(text)', 'execute'), 'anon cannot read the timing');
select t_assert(not has_function_privilege('anon', 'admin_vendor_quality(text)', 'execute'), 'anon cannot read the quality');
select t_assert(not has_function_privilege('anon', 'admin_refusal_cost(text, text)', 'execute'), 'anon cannot read the refusals');
select t_assert(not has_function_privilege('anon', 'admin_dispatch_gaps(text)', 'execute'), 'anon cannot read the gaps');
select t_assert(not has_function_privilege('anon', 'admin_stuck_orders()', 'execute'), 'anon cannot read the stuck list');
reset role;

select set_config('request.jwt.claims', '{"sub":"fe630000-0000-4000-8000-000000000001"}', false);

-- timing: the parts are read per vendor, so the shared database cannot move them
select t_assert(admin_ops_timing('7d')->>'period' = '7d', 'the timing read echoes the period');
select t_assert((admin_ops_timing('7d')->'overall') ?& array['delivered', 'accept_med',
    'accept_p90', 'prep_med', 'prep_p90', 'ride_med', 'ride_p90', 'total_med', 'total_p90',
    'late_share', 'vendor_late_share', 'rider_late_share'], 'the overall row carries every figure');
select t_assert((admin_ops_timing('7d')->'overall'->>'delivered')::int
                = (select delivered + 5 from t063_base),
  'five delivered parts, the held one left out');
select t_assert((select e = jsonb_build_object('vendor_id', 'fe631000-0000-4000-8000-00000000000a',
                     'name', '{"ar": "أ", "en": "Alpha"}'::jsonb, 'delivered', 2,
                     'accept_med', 5.0, 'accept_p90', 7.4, 'prep_med', 54.0, 'prep_p90', 73.2,
                     'ride_med', 25.0, 'ride_p90', 41.0, 'total_med', 87.5, 'total_p90', 89.5,
                     'late_share', 50.0, 'accept_late_share', 50.0,
                     'vendor_late_share', 50.0, 'rider_late_share', 50.0)
                   from jsonb_array_elements(admin_ops_timing('7d')->'by_vendor') e
                  where e->>'vendor_id' = 'fe631000-0000-4000-8000-00000000000a'),
  'the slow vendor: two deliveries, one late on every stage, the held part not counted');
select t_assert((select e = jsonb_build_object('vendor_id', 'fe631000-0000-4000-8000-00000000000b',
                     'name', '{"ar": "ب", "en": "Beta"}'::jsonb, 'delivered', 3,
                     'accept_med', 2.0, 'accept_p90', 2.8, 'prep_med', 7.0, 'prep_p90', 7.8,
                     'ride_med', 8.5, 'ride_p90', 8.9, 'total_med', 20.0, 'total_p90', 20.0,
                     'late_share', 0.0, 'accept_late_share', 0.0,
                     'vendor_late_share', 0.0, 'rider_late_share', 0.0)
                   from jsonb_array_elements(admin_ops_timing('7d')->'by_vendor') e
                  where e->>'vendor_id' = 'fe631000-0000-4000-8000-00000000000b'),
  'the clean vendor: three deliveries, the pickup one in the count and out of the rider share');
select t_assert((select (e->>'delivered')::int = 2 and (e->>'accept_med')::numeric = 5.0
                   from jsonb_array_elements(admin_ops_timing('7d')->'by_rider') e
                  where e->>'rider_id' = 'fe630000-0000-4000-8000-000000000004'),
  'the first rider carried two delivered parts');
select t_assert((select (e->>'delivered')::int = 2 and (e->>'ride_med')::numeric = 8.5
                   from jsonb_array_elements(admin_ops_timing('7d')->'by_rider') e
                  where e->>'rider_id' = 'fe630000-0000-4000-8000-000000000005'),
  'the second rider carried two delivered parts');
-- a 00:30 Cairo delivery is on the Cairo day, which is not its UTC day
select t_assert((select (e->>'delivered')::int
                   from jsonb_array_elements(admin_ops_timing('7d')->'by_day') e
                  where (e->>'day')::date = (t063_at(2, '00:30') at time zone 'Africa/Cairo')::date)
                - coalesce((select (e->>'delivered')::int
                   from jsonb_array_elements((select by_day from t063_base)) e
                  where (e->>'day')::date = (t063_at(2, '00:30') at time zone 'Africa/Cairo')::date), 0) = 2,
  'both parts of the early-morning Cairo day land on it');
select t_assert(coalesce((select (e->>'delivered')::int
                   from jsonb_array_elements(admin_ops_timing('7d')->'by_day') e
                  where (e->>'day')::date = (t063_at(2, '00:30') at time zone 'UTC')::date), 0)
                - coalesce((select (e->>'delivered')::int
                   from jsonb_array_elements((select by_day from t063_base)) e
                  where (e->>'day')::date = (t063_at(2, '00:30') at time zone 'UTC')::date), 0) = 0,
  'and none on the UTC day before it');

-- vendor quality: reject rate, admin cancels, acceptance against the alert
select t_assert((admin_vendor_quality('7d')->>'held')::int = (select held + 2 from t063_base),
  'the two held parts are counted, not listed');
select t_assert((select e = jsonb_build_object('vendor_id', 'fe631000-0000-4000-8000-00000000000a',
                     'name', '{"ar": "أ", "en": "Alpha"}'::jsonb, 'parts', 4, 'rejected', 1,
                     'reject_rate', 25.0, 'cancelled_by_admin', 1, 'accept_med_min', 5.0,
                     'accept_p90_min', 7.4, 'over_alert_share', 50.0, 'sold_out_lines', null)
                   from jsonb_array_elements(admin_vendor_quality('7d')->'vendors') e
                  where e->>'vendor_id' = 'fe631000-0000-4000-8000-00000000000a'),
  'the busy vendor: four parts, one rejected, one cancelled by the admin, half over the alert');
select t_assert((select (e->>'parts')::int = 3 and (e->>'reject_rate')::numeric = 0.0
                        and (e->>'accept_p90_min')::numeric = 2.8
                        and e->'sold_out_lines' = 'null'::jsonb
                   from jsonb_array_elements(admin_vendor_quality('7d')->'vendors') e
                  where e->>'vendor_id' = 'fe631000-0000-4000-8000-00000000000b'),
  'the clean vendor: three parts, no reject, sold out is still null');

-- refusal money: by customer, then the same rows by rider
select t_assert((select (e->>'count')::int = 3 and (e->>'fee_debt')::bigint = 3500
                        and (e->>'food_debt')::bigint = 13000
                        and (e->>'oldest_at')::timestamptz = t063_at(2, '14:00')
                        and e->>'name' = 'Customer 63a'
                   from jsonb_array_elements(admin_refusal_cost('30d', 'customer')->'rows') e
                  where e->>'key' = 'fe630000-0000-4000-8000-000000000002'),
  'customer 63a: three refusals, the fee charged once for order 11');
select t_assert((select (e->>'count')::int = 1 and (e->>'fee_debt')::bigint = 1500
                        and (e->>'food_debt')::bigint = 5000
                   from jsonb_array_elements(admin_refusal_cost('30d', 'customer')->'rows') e
                  where e->>'key' = 'fe630000-0000-4000-8000-000000000003'),
  'customer 63b: one refusal, its fee and its food');
select t_assert((select (e->>'count')::int = 2 and (e->>'fee_debt')::bigint = 4000
                        and (e->>'food_debt')::bigint = 13000
                   from jsonb_array_elements(admin_refusal_cost('30d', 'rider')->'rows') e
                  where e->>'key' = 'fe630000-0000-4000-8000-000000000004'),
  'rider 63a: two refusals on their parts, both fees');
select t_assert((select (e->>'count')::int = 2 and (e->>'fee_debt')::bigint = 1000
                        and (e->>'food_debt')::bigint = 5000
                   from jsonb_array_elements(admin_refusal_cost('30d', 'rider')->'rows') e
                  where e->>'key' = 'fe630000-0000-4000-8000-000000000005'),
  'rider 63b: the fee is not charged twice on order 11');
select t_assert(admin_refusal_cost('30d', 'customer')->'total'->>'paid_to_vendors' >= '16000',
  'the food the platform paid the vendors is in the total');
select t_assert(t063_err($q$select admin_refusal_cost('30d', 'area')$q$) = 'admin_kpi:invalid_group',
  'an unknown group is refused');

-- dispatch: the unassigned part, and the hour it took to assign one
select t_assert(admin_dispatch_gaps('7d')->'riders_available' = 'null'::jsonb,
  'rider supply stays null until the rider app writes shifts');
select t_assert((select (e->>'age_min')::numeric between 24 and 26 and e->>'status' = 'ready'
                        and e->'vendor'->>'en' = 'Gamma'
                        and e->>'order_code' = order_code('fe633000-0000-4000-8000-00000000000d')
                   from jsonb_array_elements(admin_dispatch_gaps('7d')->'unassigned') e
                  where e->>'part_id' = 'fe634000-0000-4000-8000-00000000000d'),
  'a packed part with no rider is listed, its wait counted from when it was packed');
select t_assert(not exists (select 1 from jsonb_array_elements(admin_dispatch_gaps('7d')->'unassigned') e
                  where e->>'part_id' in ('fe634000-0000-4000-8000-000000000009',
                                          'fe634000-0000-4000-8000-00000000000f')),
  'a part the vendor has not packed yet, and one still cooking, are not waiting for a rider');
select t_assert(not exists (select 1 from jsonb_array_elements(admin_dispatch_gaps('7d')->'unassigned') e
                  where e->>'part_id' in ('fe634000-0000-4000-8000-000000000002',
                                          'fe634000-0000-4000-8000-00000000000b')),
  'a part with a rider, and a held part, are not waiting for a rider');
-- the row is there at all: two of this fixture's parts were created in that hour,
-- and the assertion is >= because the hour belongs to whatever else the project
-- holds, not to this test alone
select t_assert((select (e->>'parts')::int >= 2
                   from jsonb_array_elements(admin_dispatch_gaps('7d')->'by_hour') e
                  where (e->>'hour')::int = 4
                    and (e->>'dow')::int = extract(dow from t063_at(1, '04:00') at time zone 'Africa/Cairo')::int),
  'the 04:00 Cairo hour holds the two parts this test created in it');
-- the assertion this migration exists for. Part 0a was created 04:00, offered
-- 04:05, and has no ready event, so it has no packed-to-assigned wait and is not
-- in the median; part 015 was packed at 04:20 and accepted at 04:25, so it reads
-- 5.0. Counting from created_at would put 0a in at 5.0 and 015 in at 25.0 and
-- the median would read 15.0, which is the number this test refuses.
select t_assert((select (e->>'assign_med_min')::numeric = 5.0
                   from jsonb_array_elements(admin_dispatch_gaps('7d')->'by_hour') e
                  where (e->>'hour')::int = 4
                    and (e->>'dow')::int = extract(dow from t063_at(1, '04:00') at time zone 'Africa/Cairo')::int),
  'the median wait is 5 minutes after packing, not 15 from the created_at clock');

-- stuck: one part per step, each past its own allowance
insert into alerts (kind, part_id, due_at, fired_at) values
  ('vendor_not_accepted', 'fe634000-0000-4000-8000-00000000000c',
   now() - interval '5 minutes', now() - interval '4 minutes');
select t_assert((select (e->>'stuck_over_min')::numeric = 8.0 and e->>'waiting_on' = 'vendor'
                        and (e->>'alert_fired_at')::timestamptz = now() - interval '4 minutes'
                   from jsonb_array_elements(admin_stuck_orders()->'rows') e
                  where e->>'part_id' = 'fe634000-0000-4000-8000-00000000000c'),
  'a part nobody accepted is stuck on the vendor, with its alert time');
select t_assert((select (e->>'stuck_over_min')::numeric = 10.0 and e->>'waiting_on' = 'rider'
                   from jsonb_array_elements(admin_stuck_orders()->'rows') e
                  where e->>'part_id' = 'fe634000-0000-4000-8000-00000000000d'),
  'ready with nobody dispatched is stuck on a rider');
select t_assert((select (e->>'stuck_over_min')::numeric = 10.0 and e->>'waiting_on' = 'rider'
                   from jsonb_array_elements(admin_stuck_orders()->'rows') e
                  where e->>'part_id' = 'fe634000-0000-4000-8000-00000000000e'),
  'ready with a rider who has not picked it up is stuck on the rider');
select t_assert((select (e->>'stuck_over_min')::numeric = 40.0 and e->>'waiting_on' = 'vendor'
                   from jsonb_array_elements(admin_stuck_orders()->'rows') e
                  where e->>'part_id' = 'fe634000-0000-4000-8000-00000000000f'),
  'a part past its prep allowance is stuck on the vendor');
select t_assert(not exists (select 1 from jsonb_array_elements(admin_stuck_orders()->'rows') e
                  where e->>'part_id' in ('fe634000-0000-4000-8000-000000000010',
                                          'fe634000-0000-4000-8000-00000000000b',
                                          'fe634000-0000-4000-8000-000000000001')),
  'a fresh part, a held part and a delivered part are not stuck');

rollback;
