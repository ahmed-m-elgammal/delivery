-- 0072: vendor_sales_insights. A vendor reads only their own numbers; the window
-- is Cairo days; held parts, rejected and cancelled parts stay out of sales and
-- the basket but count in the reject and cancel rates; top items sum the lines
-- of sold parts. Rolls back. Ids use the fe71 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

create function t066_at(p_days int, p_hm text) returns timestamptz
language sql stable as $$
  select ((date_trunc('day', now() at time zone 'Africa/Cairo')
           - make_interval(days => p_days) + p_hm::interval) at time zone 'Africa/Cairo')
$$;
create function t066_ev(p_part uuid, p_order uuid, p_status text, p_at timestamptz) returns void
language sql as $$
  insert into order_events (order_id, part_id, status_code, actor_role, at)
  select p_order, p_part, p_status,
         coalesce((select s.set_by_roles[1] from order_parts p
                     join status_steps s on s.flow_code = p.flow_code and s.code = p_status
                    where p.id = p_part), 'system'), p_at
$$;
create function t066_err(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $$;
grant execute on function t066_err(text) to authenticated;

insert into auth.users (id) values
  ('fe710000-0000-4000-8000-000000000001'), ('fe710000-0000-4000-8000-000000000002'),
  ('fe710000-0000-4000-8000-000000000003'), ('fe710000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name, email) values
  ('fe710000-0000-4000-8000-000000000001', 'google', true, 'Admin 71', 'admin71@test.example'),
  ('fe710000-0000-4000-8000-000000000002', 'google', true, 'Staff A 71', 'staffa71@test.example'),
  ('fe710000-0000-4000-8000-000000000003', 'google', true, 'Staff B 71', 'staffb71@test.example'),
  ('fe710000-0000-4000-8000-000000000004', 'google', true, 'Customer 71', 'cust71@test.example');
insert into user_roles (user_id, role, status) values
  ('fe710000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fe711000-0000-4000-8000-00000000000a', 'restaurant', 'vi71-a', '{"en": "Alpha"}', 'active'),
  ('fe711000-0000-4000-8000-00000000000b', 'restaurant', 'vi71-b', '{"en": "Beta"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('fe711000-0000-4000-8000-00000000000a', 'fe710000-0000-4000-8000-000000000002'),
  ('fe711000-0000-4000-8000-00000000000b', 'fe710000-0000-4000-8000-000000000003');
insert into items (id, vendor_id, name, needs_preparation) values
  ('fe712000-0000-4000-8000-00000000000a', 'fe711000-0000-4000-8000-00000000000a', '{"en": "Shawarma"}', true),
  ('fe712000-0000-4000-8000-00000000000b', 'fe711000-0000-4000-8000-00000000000a', '{"en": "Fries"}', true);

-- orders 1 delivered 10:00, 2 delivered 22:30, 3 rejected, 4 cancelled by the
-- admin, 5 held, 6 delivered twenty days ago, 7 another vendor's
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable,
                    placed_at, needs_confirmation_call) values
  ('fe713000-0000-4000-8000-000000000001', 'fe710000-0000-4000-8000-000000000004', 10000, 1000, 11000, t066_at(1, '10:00'), false),
  ('fe713000-0000-4000-8000-000000000002', 'fe710000-0000-4000-8000-000000000004', 5000, 1000, 6000, t066_at(1, '22:30'), false),
  ('fe713000-0000-4000-8000-000000000003', 'fe710000-0000-4000-8000-000000000004', 3000, 1000, 4000, t066_at(1, '12:00'), false),
  ('fe713000-0000-4000-8000-000000000004', 'fe710000-0000-4000-8000-000000000004', 2000, 1000, 3000, t066_at(1, '13:00'), false),
  ('fe713000-0000-4000-8000-000000000005', 'fe710000-0000-4000-8000-000000000004', 9000, 1000, 10000, t066_at(1, '14:00'), true),
  ('fe713000-0000-4000-8000-000000000006', 'fe710000-0000-4000-8000-000000000004', 7000, 1000, 8000, t066_at(20, '11:00'), false),
  ('fe713000-0000-4000-8000-000000000007', 'fe710000-0000-4000-8000-000000000004', 4000, 1000, 5000, t066_at(1, '11:00'), false);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, created_at) values
  ('fe714000-0000-4000-8000-000000000001', 'fe713000-0000-4000-8000-000000000001', 'fe711000-0000-4000-8000-00000000000a', 'delivery_platform', 10000, null, t066_at(1, '10:00')),
  ('fe714000-0000-4000-8000-000000000002', 'fe713000-0000-4000-8000-000000000002', 'fe711000-0000-4000-8000-00000000000a', 'delivery_platform', 5000, null, t066_at(1, '22:30')),
  ('fe714000-0000-4000-8000-000000000003', 'fe713000-0000-4000-8000-000000000003', 'fe711000-0000-4000-8000-00000000000a', 'delivery_platform', 3000, null, t066_at(1, '12:00')),
  ('fe714000-0000-4000-8000-000000000004', 'fe713000-0000-4000-8000-000000000004', 'fe711000-0000-4000-8000-00000000000a', 'delivery_platform', 2000, null, t066_at(1, '13:00')),
  ('fe714000-0000-4000-8000-000000000005', 'fe713000-0000-4000-8000-000000000005', 'fe711000-0000-4000-8000-00000000000a', 'delivery_platform', 9000, null, t066_at(1, '14:00')),
  ('fe714000-0000-4000-8000-000000000006', 'fe713000-0000-4000-8000-000000000006', 'fe711000-0000-4000-8000-00000000000a', 'delivery_platform', 7000, null, t066_at(20, '11:00')),
  ('fe714000-0000-4000-8000-000000000007', 'fe713000-0000-4000-8000-000000000007', 'fe711000-0000-4000-8000-00000000000b', 'delivery_platform', 4000, null, t066_at(1, '11:00'));
insert into order_items (id, part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('fe715000-0000-4000-8000-000000000001', 'fe714000-0000-4000-8000-000000000001', 'fe712000-0000-4000-8000-00000000000a', '{"en": "Shawarma"}', 2, 3000, 6000),
  ('fe715000-0000-4000-8000-000000000002', 'fe714000-0000-4000-8000-000000000001', 'fe712000-0000-4000-8000-00000000000b', '{"en": "Fries"}', 1, 4000, 4000),
  ('fe715000-0000-4000-8000-000000000003', 'fe714000-0000-4000-8000-000000000002', 'fe712000-0000-4000-8000-00000000000a', '{"en": "Shawarma"}', 1, 5000, 5000),
  ('fe715000-0000-4000-8000-000000000004', 'fe714000-0000-4000-8000-000000000003', 'fe712000-0000-4000-8000-00000000000b', '{"en": "Fries"}', 9, 333, 3000),
  ('fe715000-0000-4000-8000-000000000005', 'fe714000-0000-4000-8000-000000000006', 'fe712000-0000-4000-8000-00000000000a', '{"en": "Shawarma"}', 1, 7000, 7000);

do $e$
declare r record;
begin
  for r in select * from (values
    ('fe714000-0000-4000-8000-000000000001'::uuid, 'fe713000-0000-4000-8000-000000000001'::uuid, 1, '10:05'),
    ('fe714000-0000-4000-8000-000000000002', 'fe713000-0000-4000-8000-000000000002', 1, '22:35'),
    ('fe714000-0000-4000-8000-000000000006', 'fe713000-0000-4000-8000-000000000006', 20, '11:05')) v(p, o, d, hm) loop
    perform t066_ev(r.p, r.o, 'accepted', t066_at(r.d, r.hm));
    perform t066_ev(r.p, r.o, 'ready', t066_at(r.d, r.hm));
    perform t066_ev(r.p, r.o, 'picked_up', t066_at(r.d, r.hm));
    perform t066_ev(r.p, r.o, 'delivered', t066_at(r.d, r.hm));
  end loop;
end $e$;
select t066_ev('fe714000-0000-4000-8000-000000000003', 'fe713000-0000-4000-8000-000000000003', 'rejected', t066_at(1, '12:02'));
select t066_ev('fe714000-0000-4000-8000-000000000004', 'fe713000-0000-4000-8000-000000000004', 'cancelled', t066_at(1, '13:02'));
select t066_ev('fe714000-0000-4000-8000-000000000007', 'fe713000-0000-4000-8000-000000000007', 'accepted', t066_at(1, '11:02'));

-- who may read
set role authenticated;
select set_config('request.jwt.claims', '{}', false);
select t_assert(t066_err($q$select vendor_sales_insights('fe711000-0000-4000-8000-00000000000a')$q$)
  = 'vendor_insights:not_signed_in', 'nobody is turned away');
select set_config('request.jwt.claims', '{"sub":"fe710000-0000-4000-8000-000000000003"}', false);
select t_assert(t066_err($q$select vendor_sales_insights('fe711000-0000-4000-8000-00000000000a')$q$)
  = 'vendor_insights:not_your_vendor', 'another vendor cannot read these numbers');
select set_config('request.jwt.claims', '{"sub":"fe710000-0000-4000-8000-000000000004"}', false);
select t_assert(t066_err($q$select vendor_sales_insights('fe711000-0000-4000-8000-00000000000a')$q$)
  = 'vendor_insights:not_your_vendor', 'a customer cannot read them');
select t_assert(not has_function_privilege('anon', 'vendor_sales_insights(uuid, text)', 'execute'),
  'anon cannot reach the function');
select set_config('request.jwt.claims', '{"sub":"fe710000-0000-4000-8000-000000000002"}', false);
select t_assert(t066_err($q$select vendor_sales_insights('fe711000-0000-4000-8000-00000000000a', '1y')$q$)
  = 'admin_kpi:invalid_period', 'an unknown period is refused');

-- the vendor's own seven days
select t_assert(vendor_sales_insights('fe711000-0000-4000-8000-00000000000a', '7d')
  - array['from_at', 'to_at', 'top_items', 'by_hour', 'by_weekday'] = jsonb_build_object(
    'period', '7d', 'days', 7, 'received', 4, 'orders', 2, 'sales', 15000, 'avg_basket', 7500,
    'rejected', 1, 'cancelled', 1, 'reject_rate', 25.0, 'cancel_rate', 25.0),
  'seven days: four parts came in, two sold, held and old parts out, the rates over all four');
select t_assert(vendor_sales_insights('fe711000-0000-4000-8000-00000000000a', '7d')->'top_items' =
  '[{"item_id": "fe712000-0000-4000-8000-00000000000a", "name": {"en": "Shawarma"}, "quantity": 3, "sales": 11000},
    {"item_id": "fe712000-0000-4000-8000-00000000000b", "name": {"en": "Fries"}, "quantity": 1, "sales": 4000}]'::jsonb,
  'top items: sold parts only, by quantity, the rejected part lines left out');
select t_assert(vendor_sales_insights('fe711000-0000-4000-8000-00000000000a', '7d')->'by_hour' =
  '[{"hour": 10, "sales": 10000, "orders": 1}, {"hour": 22, "sales": 5000, "orders": 1}]'::jsonb,
  'orders by Cairo hour: 10:00 and 22:30');
select t_assert(vendor_sales_insights('fe711000-0000-4000-8000-00000000000a', '7d')->'by_weekday' =
  jsonb_build_array(jsonb_build_object('dow', extract(dow from t066_at(1, '12:00') at time zone 'Africa/Cairo')::int,
                                       'sales', 15000, 'orders', 2)),
  'orders by Cairo weekday');

-- thirty days brings the old part in, today holds nothing
select t_assert((vendor_sales_insights('fe711000-0000-4000-8000-00000000000a', '30d')->>'orders')::int = 3
  and (vendor_sales_insights('fe711000-0000-4000-8000-00000000000a', '30d')->>'avg_basket')::bigint = 7333,
  'thirty days: three sold parts, a basket of 73.33');
select t_assert(vendor_sales_insights('fe711000-0000-4000-8000-00000000000a', 'today')
  - array['from_at', 'to_at'] = jsonb_build_object('period', 'today', 'days', 1, 'received', 0, 'orders', 0,
    'sales', 0, 'avg_basket', 0, 'rejected', 0, 'cancelled', 0, 'reject_rate', null, 'cancel_rate', null,
    'top_items', '[]'::jsonb, 'by_hour', '[]'::jsonb, 'by_weekday', '[]'::jsonb),
  'today holds none of these parts, so the rates are null and the lists empty');

-- the admin reads any vendor
select set_config('request.jwt.claims', '{"sub":"fe710000-0000-4000-8000-000000000001"}', false);
select t_assert((vendor_sales_insights('fe711000-0000-4000-8000-00000000000b', '7d')->>'sales')::bigint = 4000,
  'the admin reads the other vendor');
reset role;

rollback;
