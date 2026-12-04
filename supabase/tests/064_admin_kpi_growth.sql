-- 0070: admin KPI growth RPCs (promo effect, vendor margin, customer trend).
-- Rolls back. Ids use the fe70 prefix.
--   C1: O1 (A, 3 days ago), O2 (B, yesterday), O6 (A and B, now)
--   C2: O3 (C, 2 days ago, platform promo, 500 off), O5 (C pickup, yesterday)
--   C3: O4 (D, 2 days ago); O7 is on hold and must count nowhere
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

alter table ledger_entries disable trigger ledger_entries_append_only;
delete from ledger_entries;
alter table ledger_entries enable trigger ledger_entries_append_only;
-- orders left by earlier tests would count in the order-based figures: park them
update orders set derived_status = 'cancelled' where derived_status = 'delivered';

insert into auth.users (id) select ('fe700000-0000-4000-8000-0000000000' || n)::uuid
  from (values ('01'),('02'),('03'),('04')) v(n);
insert into users (id, auth_provider, profile_complete, display_name, email)
select ('fe700000-0000-4000-8000-0000000000' || n)::uuid, 'google', true, 'U ' || n, 'u' || n || '@grow70.example'
  from (values ('01'),('02'),('03'),('04')) v(n);
insert into user_roles (user_id, role, status) values ('fe700000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fe701000-0000-4000-8000-00000000000a', 'restaurant', 'g70-a', '{"en": "A"}', 'active'),
  ('fe701000-0000-4000-8000-00000000000b', 'restaurant', 'g70-b', '{"en": "B"}', 'active'),
  ('fe701000-0000-4000-8000-00000000000c', 'restaurant', 'g70-c', '{"en": "C"}', 'active'),
  ('fe701000-0000-4000-8000-00000000000d', 'restaurant', 'g70-d', '{"en": "D"}', 'active');
insert into promos (id, code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by) values
  ('fe702000-0000-4000-8000-000000000001', 'G70PROMO', 'platform', 'products', 'fixed', 500,
   now() - interval '10 days', now() + interval '10 days', 'active', 'platform');

-- orders: id suffix, customer, items, fee, payable, age in days, promo discount
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable, placed_at,
                    derived_status, promo_id, discount_total) values
  ('fe703000-0000-4000-8000-000000000001', 'fe700000-0000-4000-8000-000000000002', 4000, 1000, 5000, now() - interval '3 days', 'delivered', null, 0),
  ('fe703000-0000-4000-8000-000000000002', 'fe700000-0000-4000-8000-000000000002', 3000, 1000, 4000, now() - interval '1 day', 'delivered', null, 0),
  ('fe703000-0000-4000-8000-000000000003', 'fe700000-0000-4000-8000-000000000003', 2000, 1000, 2500, now() - interval '2 days', 'delivered', 'fe702000-0000-4000-8000-000000000001', 500),
  ('fe703000-0000-4000-8000-000000000004', 'fe700000-0000-4000-8000-000000000004', 1000, 1000, 2000, now() - interval '2 days', 'delivered', null, 0),
  ('fe703000-0000-4000-8000-000000000005', 'fe700000-0000-4000-8000-000000000003', 1600, 0, 1600, now() - interval '1 day', 'delivered', null, 0),
  ('fe703000-0000-4000-8000-000000000006', 'fe700000-0000-4000-8000-000000000002', 1500, 1000, 2500, now(), 'delivered', null, 0);
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable, placed_at,
                    derived_status, needs_confirmation_call) values
  ('fe703000-0000-4000-8000-000000000007', 'fe700000-0000-4000-8000-000000000004', 9000, 1000, 10000, now(), 'delivered', true);

insert into order_parts (id, order_id, vendor_id, fulfilment, flow_code, items_total, vendor_discount, promo_discount, delivery_fee_step) values
  ('fe704000-0000-4000-8000-000000000001', 'fe703000-0000-4000-8000-000000000001', 'fe701000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 4000, 400, 0, 1000),
  ('fe704000-0000-4000-8000-000000000002', 'fe703000-0000-4000-8000-000000000002', 'fe701000-0000-4000-8000-00000000000b', 'delivery', 'delivery_platform', 3000, 0, 0, 1000),
  ('fe704000-0000-4000-8000-000000000003', 'fe703000-0000-4000-8000-000000000003', 'fe701000-0000-4000-8000-00000000000c', 'delivery', 'delivery_platform', 2000, 0, 500, 1000),
  ('fe704000-0000-4000-8000-000000000004', 'fe703000-0000-4000-8000-000000000004', 'fe701000-0000-4000-8000-00000000000d', 'delivery', 'delivery_platform', 1000, 0, 0, 1000),
  ('fe704000-0000-4000-8000-000000000005', 'fe703000-0000-4000-8000-000000000005', 'fe701000-0000-4000-8000-00000000000c', 'pickup', 'pickup', 1600, 0, 0, 0),
  ('fe704000-0000-4000-8000-000000000006', 'fe703000-0000-4000-8000-000000000006', 'fe701000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 1000, 0, 0, 600),
  ('fe704000-0000-4000-8000-000000000007', 'fe703000-0000-4000-8000-000000000006', 'fe701000-0000-4000-8000-00000000000b', 'delivery', 'delivery_platform', 500, 0, 0, 400),
  ('fe704000-0000-4000-8000-000000000008', 'fe703000-0000-4000-8000-000000000007', 'fe701000-0000-4000-8000-00000000000d', 'delivery', 'delivery_platform', 9000, 0, 0, 1000);
update order_parts set status_code = 'delivered' where fulfilment = 'delivery'
  and order_id::text like 'fe703000-%';
update order_parts set status_code = 'collected' where id = 'fe704000-0000-4000-8000-000000000005';

-- the commission the delivery booked (part_id null, once per order), and a refusal payout to vendor D
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount) values
  ('platform', platform_account_id(), 'fe703000-0000-4000-8000-000000000001', 'platform_fee', 200),
  ('platform', platform_account_id(), 'fe703000-0000-4000-8000-000000000002', 'platform_fee', 200),
  ('platform', platform_account_id(), 'fe703000-0000-4000-8000-000000000003', 'platform_fee', 200),
  ('platform', platform_account_id(), 'fe703000-0000-4000-8000-000000000004', 'platform_fee', 200),
  ('platform', platform_account_id(), 'fe703000-0000-4000-8000-000000000006', 'platform_fee', 250),
  ('platform', platform_account_id(), 'fe703000-0000-4000-8000-000000000007', 'platform_fee', 100);
insert into ledger_entries (account_type, account_id, entry_type, amount) values
  ('vendor', 'fe701000-0000-4000-8000-00000000000d', 'refusal_food_due', 700);

create or replace function t_grow_msg(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_grow_msg(text) to authenticated;

-- access
select t_assert(not has_function_privilege('anon', 'admin_vendor_margin(text)', 'execute'), 'anon cannot read vendor margin');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe700000-0000-4000-8000-000000000002"}', false);
select t_assert(t_grow_msg($q$select admin_promo_effect('30d')$q$) = 'admin_orders:not_admin', 'a customer cannot read promo effect');
select t_assert(t_grow_msg($q$select admin_vendor_margin('30d')$q$) = 'admin_orders:not_admin', 'a customer cannot read vendor margin');
select t_assert(t_grow_msg($q$select admin_customer_trend('30d')$q$) = 'admin_orders:not_admin', 'a customer cannot read the trend');
select set_config('request.jwt.claims', '', false);
select t_assert(t_grow_msg($q$select admin_customer_trend('30d')$q$) = 'admin_orders:not_signed_in', 'nobody gets an error');
select set_config('request.jwt.claims', '{"sub":"fe700000-0000-4000-8000-000000000001"}', false);
select t_assert(t_grow_msg($q$select admin_vendor_margin('year')$q$) = 'admin_kpi:invalid_period', 'an unknown period is refused');

create temporary table kpi_trend on commit drop as select admin_customer_trend('30d') as j;
create temporary table kpi_margin on commit drop as select admin_vendor_margin('30d') as j;
create temporary table kpi_promo on commit drop as select admin_promo_effect('30d') as j;
grant select on kpi_trend, kpi_margin, kpi_promo to authenticated;

-- customer trend: six delivered orders, the held one is out
select t_assert((select (j -> 'totals' ->> 'orders')::int from kpi_trend) = 6, 'six delivered orders, the held one is left out');
select t_assert((select (j -> 'totals' ->> 'customers')::int from kpi_trend) = 3, 'three customers');
select t_assert((select (j -> 'totals' ->> 'new')::int from kpi_trend) = 3, 'three first orders');
select t_assert((select (j -> 'totals' ->> 'repeat')::int from kpi_trend) = 3, 'three orders from customers who had ordered before');
select t_assert((select (j -> 'totals' ->> 'aov')::bigint from kpi_trend) = 2183, 'AOV is items over orders (13100 / 6)');
select t_assert((select (j -> 'totals' ->> 'aov_with_fee')::bigint from kpi_trend) = 2933, 'AOV with fee is payable over orders (17600 / 6)');
select t_assert((select (j -> 'totals' ->> 'orders_per_active')::numeric from kpi_trend) = 2.00, 'two orders per active customer');
select t_assert((select (j -> 'totals' ->> 'repeat_rate_30d')::numeric from kpi_trend) = 66.7, 'two of three new customers came back inside 30 days');
select t_assert((select jsonb_array_length(j -> 'by_day') from kpi_trend) = 30, 'one row per Cairo day');
select t_assert((select (d ->> 'orders')::int from kpi_trend, jsonb_array_elements(j -> 'by_day') d
  where (d ->> 'day')::date = (now() at time zone 'Africa/Cairo')::date) = 1, 'today has one order');
select t_assert((select (d ->> 'repeat_orders')::int from kpi_trend, jsonb_array_elements(j -> 'by_day') d
  where (d ->> 'day')::date = (now() at time zone 'Africa/Cairo')::date) = 1, 'and it is a repeat order');
select t_assert((admin_customer_trend('today') -> 'totals' ->> 'orders')::int = 1, 'the today period holds one order');

-- vendor margin
select t_assert((select (v ->> 'gmv')::bigint from kpi_margin, jsonb_array_elements(j -> 'vendors') v
  where v ->> 'vendor_id' = 'fe701000-0000-4000-8000-00000000000a') = 5000, 'vendor A sales are 4000 plus 1000');
select t_assert((select (v ->> 'payable')::bigint from kpi_margin, jsonb_array_elements(j -> 'vendors') v
  where v ->> 'vendor_id' = 'fe701000-0000-4000-8000-00000000000a') = 4600, 'vendor A is owed sales minus its own discount');
select t_assert((select (v ->> 'commission_allocated')::bigint from kpi_margin, jsonb_array_elements(j -> 'vendors') v
  where v ->> 'vendor_id' = 'fe701000-0000-4000-8000-00000000000a') = 350, 'A gets 200 plus 600/1000 of the 250 split by fee step');
select t_assert((select (v ->> 'commission_allocated')::bigint from kpi_margin, jsonb_array_elements(j -> 'vendors') v
  where v ->> 'vendor_id' = 'fe701000-0000-4000-8000-00000000000b') = 300, 'B gets 200 plus 400/1000 of the 250');
select t_assert((select (v ->> 'platform_margin')::bigint from kpi_margin, jsonb_array_elements(j -> 'vendors') v
  where v ->> 'vendor_id' = 'fe701000-0000-4000-8000-00000000000c') = -300, 'C margin is commission 200 minus the 500 promo it carried');
select t_assert((select (v ->> 'gmv')::bigint from kpi_margin, jsonb_array_elements(j -> 'vendors') v
  where v ->> 'vendor_id' = 'fe701000-0000-4000-8000-00000000000c') = 3600, 'a pickup adds sales to C');
select t_assert((select (v ->> 'gmv')::bigint from kpi_margin, jsonb_array_elements(j -> 'vendors') v
  where v ->> 'vendor_id' = 'fe701000-0000-4000-8000-00000000000d') = 1000, 'the held order adds nothing to D');
select t_assert((select (v ->> 'refusal_food_paid')::bigint from kpi_margin, jsonb_array_elements(j -> 'vendors') v
  where v ->> 'vendor_id' = 'fe701000-0000-4000-8000-00000000000d') = 700, 'the food paid on a refusal is shown');
select t_assert((select (j -> 'top3' ->> 'gmv_share')::numeric from kpi_margin) = 92.4, 'top three hold 12100 of 13100 sales');
select t_assert((select (j -> 'top3' ->> 'rest_gmv_share')::numeric from kpi_margin) = 7.6, 'the rest hold 7.6 percent');
select t_assert((select (j -> 'top3' ->> 'revenue_share')::numeric from kpi_margin) = 81.0, 'top three hold 850 of 1050 commission');
select t_assert((select (j -> 'top3' -> 'vendors' -> 0 ->> 'vendor_id') from kpi_margin) = 'fe701000-0000-4000-8000-00000000000a',
  'the biggest vendor is first');

-- promo effect
select t_assert((select (j -> 'total' ->> 'cost')::bigint from kpi_promo) = 500, 'promo cost is the order discount');
select t_assert((select (j -> 'total' ->> 'uses')::int from kpi_promo) = 1, 'one use');
select t_assert((select (p ->> 'repeat_rate')::numeric from kpi_promo, jsonb_array_elements(j -> 'promos') p
  where p ->> 'code' = 'G70PROMO') = 100.0, 'the promo customer ordered again inside the window');
select t_assert((select (p ->> 'orders_after')::int from kpi_promo, jsonb_array_elements(j -> 'promos') p
  where p ->> 'code' = 'G70PROMO') = 1, 'with one later order');
select t_assert((select (j -> 'total' ->> 'baseline_repeat_rate')::numeric from kpi_promo) = 50.0,
  'the customers without a promo came back at 50 percent (C1 yes, C3 no; the held order does not count)');
select t_assert((select (j ->> 'window_days')::int from kpi_promo) = 30, 'the window is the setting');

reset role;
rollback;
