-- budgets.sql: the paths that matter, timed, against a budget.
--
-- 001 checks plan shapes and 002 checks four hot reads. Neither answers the
-- question a release asks: is the thing the customer, the vendor or the rider
-- waits for fast enough. This file times each of those paths end to end on the
-- launch seed (seed_1_catalog.sql, seed_2_history.sql: 40,000
-- orders, 43,000 parts, 147,000 ledger rows) and fails with the number it got
-- and the budget it broke.
--
-- A budget is a mean over N calls after one warm pass: one call on a CI runner
-- is noisy, and the mean is closer to what a person feels over a session. Each
-- budget was set from a measurement on this seed with headroom; the comment on
-- the line says where the number came from. The worst single call is printed
-- beside the mean so a tail that the mean hides is still visible.
--
-- Runs in one transaction and rolls back: place_order really places orders,
-- and the seed has to look the same on the next run for the numbers to be
-- comparable.
--
-- psql "$DB" -v ON_ERROR_STOP=1 -f supabase/perf/budgets.sql

\set ON_ERROR_STOP on
begin;

-- The seed must be there. A budget run on an empty database measures nothing
-- and passes everything, which is worse than failing.
do $$
declare v_orders bigint;
begin
  select count(*) into v_orders from orders;
  if v_orders < 40000 then
    raise exception 'perf: the launch seed is missing (% orders, need 40000). Run tools/run_perf_budgets.sh, not this file alone.', v_orders;
  end if;
end $$;

-- On a scratch Postgres the auth.uid() stub returns null, so nothing here
-- could be called as a person. This is the same replacement 008_rls_roles.sql
-- makes: read the claim the way the managed built-in does. On Supabase the
-- schema is read-only and the built-in is already that function.
do $wrap$
begin
  execute $fn$
    create or replace function auth.uid() returns uuid language sql stable as $body$
      select coalesce(
        nullif(current_setting('request.jwt.claim.sub', true), ''),
        nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
    $body$
  $fn$;
exception when insufficient_privilege then
  raise notice 'auth.uid replacement skipped (read-only auth schema)';
end $wrap$;

-- Results ride in a session setting, not a temp table: the tracking read runs
-- as the signed-in customer (role authenticated) and could not write a table.
select set_config('perf.results', '[]', true);

-- Time one statement N times. p_template is a format() template; %s is the
-- iteration number, so a path that writes can vary its idempotency key.
--
-- The budgets. Each is 4x the mean measured on this seed, rounded up to the
-- next whole millisecond, with a floor of 5 ms: below that the number is timer
-- noise on a shared runner rather than work. The measured means, on the seed
-- above with a warm cache:
--   quote_cart one vendor     0.7 ms  -> 5  (floor)
--   quote_cart two vendors    0.8 ms  -> 5  (floor)
--   place_order one vendor    1.5 ms  -> 6
--   place_order two vendors   1.5 ms  -> 6
--   vendor board              1.8 ms  -> 8
--   rider pool                6.5 ms  -> 30
--   admin orders search      83.1 ms  -> 340
--   settlements              13.5 ms  -> 55
--   customer order tracking   1.4 ms  -> 5  (floor)
-- Four times is the headroom: a CI runner a little slower than the machine
-- these were taken on still passes, and a path that loses its index or grows a
-- per-row call does not. The write paths are timed inside a transaction and so
-- exclude commit, which on real hardware adds a few ms this number does not
-- contain; the 4x is what covers that difference.
create or replace function pg_temp.time_path(
  p_path text, p_budget_ms numeric, p_iters int, p_template text)
returns void language plpgsql as $$
declare
  v_total numeric := 0;
  v_worst numeric := 0;
  v_one numeric;
  v_t0 timestamptz;
  i int;
begin
  execute format(p_template, 0);  -- warm: plan cache, first page reads
  for i in 1..p_iters loop
    v_t0 := clock_timestamp();
    execute format(p_template, i);
    v_one := extract(epoch from clock_timestamp() - v_t0) * 1000;
    v_total := v_total + v_one;
    v_worst := greatest(v_worst, v_one);
  end loop;
  perform set_config('perf.results', (
    current_setting('perf.results')::jsonb || jsonb_build_array(jsonb_build_object(
      'path', p_path, 'budget_ms', p_budget_ms, 'iters', p_iters,
      'mean_ms', round(v_total / p_iters, 1), 'max_ms', round(v_worst, 1))))::text, true);
end $$;

-- ---------------------------------------------------------------- reads
-- a customer's cart, priced exactly as checkout will price it
select set_config('request.jwt.claims',
  '{"sub":"c0000000-0000-0000-0000-000000000001"}', true);
select pg_temp.time_path('quote_cart, one vendor', 5, 40,
  $q$select quote_cart('c1000000-0000-0000-0000-000000000001'::uuid,
     '[{"variant_id":"f4000000-0000-0000-0000-000000000001","quantity":2},
       {"variant_id":"f4000000-0000-0000-0000-000000000003","quantity":1}]'::jsonb,
     'delivery')$q$);
select pg_temp.time_path('quote_cart, two vendors', 5, 40,
  $q$select quote_cart('c1000000-0000-0000-0000-000000000001'::uuid,
     '[{"variant_id":"f4000000-0000-0000-0000-000000000001","quantity":2},
       {"variant_id":"f4000000-0000-0000-0000-000000000051","quantity":1}]'::jsonb,
     'delivery')$q$);

-- the vendor's live board, read every time the vendor opens or refreshes it
select set_config('request.jwt.claims',
  '{"sub":"b0000000-0000-0000-0000-000000000001"}', true);
select pg_temp.time_path('vendor board', 8, 40,
  $q$select vendor_board('f1000000-0000-0000-0000-000000000001'::uuid)$q$);

-- the rider's claim pool, polled on a timer by every online rider
select set_config('request.jwt.claims',
  '{"sub":"e0000000-0000-0000-0000-000000000001"}', true);
select pg_temp.time_path('rider pool', 30, 40, $q$select rider_pool()$q$);

-- the admin order list with a search term typed into it
select set_config('request.jwt.claims',
  '{"sub":"aaaa0000-0000-0000-0000-000000000001"}', true);
select pg_temp.time_path('admin orders search by name', 340, 25,
  $q$select admin_orders_search(p_query => 'Customer 12', p_size => 20)$q$);
select pg_temp.time_path('settlements, rider balances', 55, 25,
  $q$select admin_settlement_accounts('rider')$q$);

-- ------------------------------------------------------------ DIAG (temporary)
-- Where the settlements read spends its time. Removed in the commit that fixes
-- it; kept in history as the measurement the fix was made from.
\echo == diag: shift_money(null), one call
explain (analyze, costs off) select * from shift_money(null::uuid);

\echo == diag: shift_money(null) once per rider, the shape admin_settlement_accounts asks for
explain (analyze, costs off)
select count(*) from riders r
  left join lateral shift_money(null::uuid) f on true
 where r.vendor_id is null;

\echo == diag: the shift pick alone, once per rider
explain (analyze, costs off)
select count(*) from riders r
  left join lateral (select s2.id from shifts s2
                      where s2.rider_id = r.user_id and s2.ended_at is not null
                        and not exists (select 1 from settlements st2 where st2.shift_id = s2.id)
                      order by s2.ended_at desc limit 1) sh on true
 where r.vendor_id is null;

\echo == diag: the settlements read itself
explain (analyze, costs off)
select coalesce((
  select jsonb_agg(jsonb_build_object(
    'account_id', r.user_id, 'name', jsonb_build_object('en', u.display_name, 'ar', u.display_name),
    'balance', coalesce(b.bal, 0), 'last_settled_at', s.at,
    'shift', case when sh.id is null then null else jsonb_build_object(
      'id', sh.id, 'started_at', sh.started_at, 'ended_at', sh.ended_at,
      'orders', coalesce(f.orders, 0), 'collected', coalesce(f.collected, 0),
      'earned', coalesce(f.earned, 0), 'net', coalesce(f.net, 0)) end)
    order by coalesce(b.bal, 0) desc, u.display_name)
  from riders r
  join users u on u.id = r.user_id
  left join (select account_id, sum(amount) bal from ledger_entries
              where account_type = 'rider' group by account_id) b on b.account_id = r.user_id
  left join (select account_id, max(settled_at) at from settlements
              where account_type = 'rider' group by account_id) s on s.account_id = r.user_id
  left join lateral (select s2.id, s2.started_at, s2.ended_at from shifts s2
                      where s2.rider_id = r.user_id and s2.ended_at is not null
                        and not exists (select 1 from settlements st2 where st2.shift_id = s2.id)
                      order by s2.ended_at desc limit 1) sh on true
  left join lateral shift_money(sh.id) f on sh.id is not null
  where r.vendor_id is null), '[]'::jsonb);

-- the customer's order screen: the order with its parts, each part's vendor
-- and lines, and the status events. This is the PostgREST select the app makes
-- in packages/orders/lib/src/data/supabase_orders_gateway.dart (_orderColumns
-- plus order_events), written out as SQL and run as the signed-in customer, so
-- row level security is part of the number.
select set_config('request.jwt.claims',
  '{"sub":"c0000000-0000-0000-0000-000000000001"}', true);
set local role authenticated;
select pg_temp.time_path('customer order tracking', 5, 40,
  $q$select o.id, o.derived_status, o.placed_at, o.items_total, o.delivery_fee_total,
            o.total_payable, o.payment_method, o.cancelled_at, o.cancel_reason,
            (select jsonb_agg(jsonb_build_object(
                      'id', p.id, 'vendor_id', p.vendor_id, 'flow_code', p.flow_code,
                      'status_code', p.status_code, 'items_total', p.items_total,
                      'prep_time_min', p.prep_time_min, 'accepted_at', p.accepted_at,
                      'cancellable_until', p.cancellable_until,
                      'vendors', jsonb_build_object('name', v.name),
                      'order_items', (select jsonb_agg(jsonb_build_object(
                              'variant_id', i.variant_id, 'quantity', i.quantity,
                              'unit_price', i.unit_price, 'line_total', i.line_total))
                         from order_items i where i.part_id = p.id)))
               from order_parts p left join vendors v on v.id = p.vendor_id
              where p.order_id = o.id),
            (select jsonb_agg(jsonb_build_object(
                      'status_code', e.status_code, 'part_id', e.part_id, 'at', e.at))
               from order_events e where e.order_id = o.id)
       from orders o
      where o.id = (select id from orders
                     where customer_id = 'c0000000-0000-0000-0000-000000000001'::uuid
                     order by placed_at desc limit 1)$q$);
reset role;

-- --------------------------------------------------------------- writes
-- checkout, one vendor: the order, its part, its lines, its first event and
-- the idempotency row, in one call
select set_config('request.jwt.claims',
  '{"sub":"c0000000-0000-0000-0000-000000000001"}', true);
select pg_temp.time_path('place_order, one vendor', 6, 25,
  $q$select place_order('c1000000-0000-0000-0000-000000000001'::uuid,
     '[{"variant_id":"f4000000-0000-0000-0000-000000000001","quantity":2},
       {"variant_id":"f4000000-0000-0000-0000-000000000003","quantity":1}]'::jsonb,
     null, 'delivery', 'perf-single-%s')$q$);
select pg_temp.time_path('place_order, two vendors', 6, 25,
  $q$select place_order('c1000000-0000-0000-0000-000000000001'::uuid,
     '[{"variant_id":"f4000000-0000-0000-0000-000000000001","quantity":2},
       {"variant_id":"f4000000-0000-0000-0000-000000000051","quantity":1}]'::jsonb,
     null, 'delivery', 'perf-multi-%s')$q$);

-- --------------------------------------------------------------- verdict
\pset format aligned
select r ->> 'path' as path,
       (r ->> 'iters')::int as iters,
       (r ->> 'mean_ms')::numeric as mean_ms,
       (r ->> 'max_ms')::numeric as max_ms,
       (r ->> 'budget_ms')::numeric as budget_ms,
       case when (r ->> 'mean_ms')::numeric > (r ->> 'budget_ms')::numeric
            then 'OVER' else 'ok' end as verdict
  from jsonb_array_elements(current_setting('perf.results')::jsonb) r
 order by (r ->> 'mean_ms')::numeric desc;

do $$
declare
  r jsonb;
  v_bad text[] := '{}';
begin
  for r in select * from jsonb_array_elements(current_setting('perf.results')::jsonb) loop
    if (r ->> 'mean_ms')::numeric > (r ->> 'budget_ms')::numeric then
      v_bad := v_bad || format('%s: %s ms mean over %s runs, budget %s ms',
                               r ->> 'path', r ->> 'mean_ms', r ->> 'iters', r ->> 'budget_ms');
    end if;
  end loop;
  if cardinality(v_bad) > 0 then
    raise exception 'PERF BUDGET FAILED: %', array_to_string(v_bad, ' | ');
  end if;
end $$;

rollback;
