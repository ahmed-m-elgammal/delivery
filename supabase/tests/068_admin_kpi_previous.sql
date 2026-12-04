-- 0074: the previous-window block on the money, promo, margin and trend RPCs.
-- Rolls back. Ids use the fe74 prefix.
--   O1: delivered yesterday (the current 7d window), fee 1000, commission 200
--   O2: delivered ten days ago (the previous window), platform promo 500 off, fee 2000, commission 450
--   O3: delivered forty days ago (in neither window), fee 3000, commission 700
-- Ledger rows carry the order's own time, because the money figures read
-- ledger_entries.created_at, not orders.placed_at.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

alter table ledger_entries disable trigger ledger_entries_append_only;
delete from ledger_entries;
alter table ledger_entries enable trigger ledger_entries_append_only;
-- orders left by earlier tests would count in the order-based figures: park them
update orders set derived_status = 'cancelled' where derived_status = 'delivered';

insert into auth.users (id) select ('fe740000-0000-4000-8000-0000000000' || n)::uuid
  from (values ('01'),('02')) v(n);
insert into users (id, auth_provider, profile_complete, display_name, email)
select ('fe740000-0000-4000-8000-0000000000' || n)::uuid, 'google', true, 'U ' || n, 'u' || n || '@prev74.example'
  from (values ('01'),('02')) v(n);
insert into user_roles (user_id, role, status) values ('fe740000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fe741000-0000-4000-8000-00000000000a', 'restaurant', 'prev74-a', '{"en": "A"}', 'active');
insert into promos (id, code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by) values
  ('fe742000-0000-4000-8000-000000000001', 'PREV74', 'platform', 'products', 'fixed', 500,
   now() - interval '60 days', now() + interval '10 days', 'active', 'platform');

insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable, placed_at,
                    derived_status, promo_id, discount_total) values
  ('fe743000-0000-4000-8000-000000000001', 'fe740000-0000-4000-8000-000000000002', 2000, 1000, 3000,
   now() - interval '1 day', 'delivered', null, 0),
  ('fe743000-0000-4000-8000-000000000002', 'fe740000-0000-4000-8000-000000000002', 4000, 2000, 5500,
   now() - interval '10 days', 'delivered', 'fe742000-0000-4000-8000-000000000001', 500),
  ('fe743000-0000-4000-8000-000000000003', 'fe740000-0000-4000-8000-000000000002', 6000, 3000, 9000,
   now() - interval '40 days', 'delivered', null, 0);
insert into order_parts (id, order_id, vendor_id, fulfilment, flow_code, items_total, delivery_fee_step) values
  ('fe744000-0000-4000-8000-000000000001', 'fe743000-0000-4000-8000-000000000001', 'fe741000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 2000, 1000),
  ('fe744000-0000-4000-8000-000000000002', 'fe743000-0000-4000-8000-000000000002', 'fe741000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 4000, 2000),
  ('fe744000-0000-4000-8000-000000000003', 'fe743000-0000-4000-8000-000000000003', 'fe741000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 6000, 3000);
update order_parts set status_code = 'delivered' where order_id::text like 'fe743000-%';

-- the commission each delivery booked, at the time the order was placed
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount, created_at) values
  ('platform', platform_account_id(), 'fe743000-0000-4000-8000-000000000001', 'platform_fee', 200, now() - interval '1 day'),
  ('platform', platform_account_id(), 'fe743000-0000-4000-8000-000000000002', 'platform_fee', 450, now() - interval '10 days'),
  ('platform', platform_account_id(), 'fe743000-0000-4000-8000-000000000003', 'platform_fee', 700, now() - interval '40 days');

create or replace function t_prev_msg(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_prev_msg(text) to authenticated;

-- the range functions are internal
select t_assert(not has_function_privilege('anon', 'admin_revenue_range(timestamptz, timestamptz, int, text)', 'execute'),
  'anon cannot call the revenue range function');
select t_assert(not has_function_privilege('authenticated', 'admin_customer_trend_range(timestamptz, timestamptz, int, text)', 'execute'),
  'a signed-in user cannot call the trend range function directly');
select t_assert(has_function_privilege('authenticated', 'admin_revenue(text)', 'execute'),
  'the public revenue RPC is still open to signed-in users');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe740000-0000-4000-8000-000000000002"}', false);
select t_assert(t_prev_msg($q$select admin_revenue('7d')$q$) = 'admin_orders:not_admin', 'a customer cannot read revenue');
select set_config('request.jwt.claims', '{"sub":"fe740000-0000-4000-8000-000000000001"}', false);
select t_assert(t_prev_msg($q$select admin_vendor_margin('year')$q$) = 'admin_kpi:invalid_period', 'an unknown period is still refused');

create temporary table prev74_revenue on commit drop as select admin_revenue('7d') as j;
create temporary table prev74_trend on commit drop as select admin_customer_trend('7d') as j;
create temporary table prev74_promo on commit drop as select admin_promo_effect('7d') as j;
create temporary table prev74_margin on commit drop as select admin_vendor_margin('7d') as j;
grant select on prev74_revenue, prev74_trend, prev74_promo, prev74_margin to authenticated;

-- every RPC carries the block
select t_assert(jsonb_typeof((select j -> 'previous' from prev74_revenue)) = 'object', 'revenue carries a previous block');
select t_assert(jsonb_typeof((select j -> 'previous' from prev74_trend)) = 'object', 'the trend carries a previous block');
select t_assert(jsonb_typeof((select j -> 'previous' from prev74_promo)) = 'object', 'the promo effect carries a previous block');
select t_assert(jsonb_typeof((select j -> 'previous' from prev74_margin)) = 'object', 'the vendor margin carries a previous block');

-- the block is the window just before the current one, of the same length
select t_assert((select (j -> 'previous' ->> 'to_at')::timestamptz from prev74_revenue)
                = (select (j ->> 'from_at')::timestamptz from prev74_revenue),
  'the previous window ends where the current one starts');
select t_assert((select (j ->> 'to_at')::timestamptz - (j ->> 'from_at')::timestamptz from prev74_revenue)
                = (select (j -> 'previous' ->> 'to_at')::timestamptz - (j -> 'previous' ->> 'from_at')::timestamptz from prev74_revenue),
  'and is as long as the current one');
select t_assert((select jsonb_array_length(j -> 'previous' -> 'by_day') from prev74_revenue) = 7,
  'the previous window has one row per day, like the current one');
select t_assert((select (j -> 'previous' -> 'by_day' -> 0 ->> 'day') from prev74_revenue)
                < (select (j -> 'by_day' -> 0 ->> 'day') from prev74_revenue),
  'the previous days come before the current ones');

-- money: each window holds its own ledger rows and nothing else
select t_assert((select (j ->> 'commission')::bigint from prev74_revenue) = 200,
  'the current commission is the fee booked yesterday');
select t_assert((select (j -> 'previous' ->> 'commission')::bigint from prev74_revenue) = 450,
  'the previous commission is the fee booked ten days ago');
select t_assert((select sum((d ->> 'commission')::bigint) from prev74_revenue, jsonb_array_elements(j -> 'by_day') d) = 200,
  'the current days add up to the current commission');
select t_assert((select sum((d ->> 'commission')::bigint) from prev74_revenue, jsonb_array_elements(j -> 'previous' -> 'by_day') d) = 450,
  'the previous days add up to the previous commission');
select t_assert((select (j ->> 'commission')::bigint + (j -> 'previous' ->> 'commission')::bigint from prev74_revenue) = 650,
  'the forty day old fee is in neither window');
select t_assert((select (j -> 'previous' ->> 'period') from prev74_revenue) = '7d', 'the previous block names the same period');

-- customer trend
select t_assert((select (j -> 'totals' ->> 'orders')::int from prev74_trend) = 1, 'one order in the current window');
select t_assert((select (j -> 'previous' -> 'totals' ->> 'orders')::int from prev74_trend) = 1, 'one order in the previous window');
select t_assert((select (j -> 'previous' -> 'totals' ->> 'aov')::bigint from prev74_trend) = 4000,
  'the previous average order is the ten day old order');
select t_assert((select (j -> 'previous' -> 'totals' ->> 'new')::int from prev74_trend) = 0,
  'the customer had already ordered, so the previous window adds no new customer');
select t_assert((select (j -> 'previous' -> 'totals' ->> 'repeat')::int from prev74_trend) = 1,
  'and counts the ten day old order as a repeat');
select t_assert((select jsonb_array_length(j -> 'previous' -> 'by_day') from prev74_trend) = 7,
  'the previous trend has one row per day');

-- promo effect: the platform promo was used ten days ago, not this week
select t_assert((select (j -> 'total' ->> 'uses')::int from prev74_promo) = 0, 'no promo use in the current window');
select t_assert((select (j -> 'previous' -> 'total' ->> 'uses')::int from prev74_promo) = 1, 'one promo use in the previous window');
select t_assert((select (j -> 'previous' -> 'total' ->> 'cost')::bigint from prev74_promo) = 500, 'the previous promo cost is the discount given');
select t_assert((select (p ->> 'uses')::int from prev74_promo, jsonb_array_elements(j -> 'previous' -> 'promos') p
                 where p ->> 'code' = 'PREV74') = 1, 'the previous promo row lists the promo');

-- vendor margin: the previous window holds the ten day old sale
select t_assert((select (v ->> 'gmv')::bigint from prev74_margin, jsonb_array_elements(j -> 'vendors') v
                 where v ->> 'vendor_id' = 'fe741000-0000-4000-8000-00000000000a') = 2000,
  'current sales are the part from yesterday');
select t_assert((select (v ->> 'gmv')::bigint from prev74_margin, jsonb_array_elements(j -> 'previous' -> 'vendors') v
                 where v ->> 'vendor_id' = 'fe741000-0000-4000-8000-00000000000a') = 4000,
  'previous sales are the ten day old part');
select t_assert((select (v ->> 'commission_allocated')::bigint from prev74_margin, jsonb_array_elements(j -> 'previous' -> 'vendors') v
                 where v ->> 'vendor_id' = 'fe741000-0000-4000-8000-00000000000a') = 450,
  'the previous commission allocated is the fee of that order');
select t_assert((select (j -> 'previous' -> 'top3' ->> 'gmv_share')::numeric from prev74_margin) = 100,
  'one vendor holds the whole previous window');

select set_config('request.jwt.claims', '', false);
rollback;
