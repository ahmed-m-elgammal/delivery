-- Performance: hot queries must use indexes, never a sequential scan on a big
-- table. Loads synthetic volume, runs EXPLAIN, collects every failure and
-- raises once at the end with the full list. Rolls back.
begin;
set local session_replication_role = replica; -- skip triggers for the bulk load only

insert into auth.users (id) select ('c1000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid from generate_series(1, 300) g;
insert into users (id, auth_provider) select ('c1000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, 'google' from generate_series(1, 300) g;
insert into vendors (id, type_code, slug, name, status)
  select ('c2000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, 'restaurant', 'perf-' || g, '{"en":"V"}', 'active' from generate_series(1, 50) g;
insert into orders (id, customer_id, placed_at, scheduled_for, derived_status)
  select ('c3000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
         ('c1000000-0000-0000-0000-' || lpad((1 + g % 300)::text, 12, '0'))::uuid,
         now() - (g || ' minutes')::interval,
         case when g % 20 = 0 then now() + interval '2 hours' end,
         (array['placed','accepted','preparing','delivered','cancelled'])[1 + g % 5]
    from generate_series(1, 40000) g;
insert into order_parts (id, order_id, vendor_id, flow_code, status_code, rider_id, release_at)
  select ('c4000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
         ('c3000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
         ('c2000000-0000-0000-0000-' || lpad((1 + g % 50)::text, 12, '0'))::uuid,
         'delivery_platform', (array['placed','accepted','preparing','delivered','cancelled'])[1 + g % 5],
         case when g % 3 = 0 then ('c1000000-0000-0000-0000-' || lpad((1 + g % 300)::text, 12, '0'))::uuid end,
         now() + (g % 100 || ' minutes')::interval
    from generate_series(1, 40000) g;
insert into order_events (order_id, part_id, status_code, at)
  select ('c3000000-0000-0000-0000-' || lpad((1 + g % 40000)::text, 12, '0'))::uuid,
         ('c4000000-0000-0000-0000-' || lpad((1 + g % 40000)::text, 12, '0'))::uuid, 'placed', now() - (g || ' seconds')::interval
    from generate_series(1, 120000) g;
insert into ledger_entries (account_type, account_id, order_id, part_id, entry_type, amount)
  select 'rider', ('c1000000-0000-0000-0000-' || lpad((1 + g % 300)::text, 12, '0'))::uuid,
         ('c3000000-0000-0000-0000-' || lpad((1 + g % 40000)::text, 12, '0'))::uuid,
         ('c4000000-0000-0000-0000-' || lpad((1 + g % 40000)::text, 12, '0'))::uuid, 'adjustment', 100
    from generate_series(1, 80000) g;
insert into notifications (user_id, order_id, type, created_at)
  select ('c1000000-0000-0000-0000-' || lpad((1 + g % 300)::text, 12, '0'))::uuid,
         ('c3000000-0000-0000-0000-' || lpad((1 + g % 40000)::text, 12, '0'))::uuid, 'status', now() - (g || ' seconds')::interval
    from generate_series(1, 80000) g;
insert into items (vendor_id, name)
  select ('c2000000-0000-0000-0000-' || lpad((1 + g % 50)::text, 12, '0'))::uuid, '{"en":"i"}' from generate_series(1, 30000) g;
insert into order_items (part_id, item_name, quantity, unit_price, line_total)
  select ('c4000000-0000-0000-0000-' || lpad((1 + g % 40000)::text, 12, '0'))::uuid, '{"en":"i"}', 1, 100, 100 from generate_series(1, 80000) g;
insert into promos (id, code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by)
  select ('c5000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, 'PERF' || g, 'platform', 'products', 'percent', 5, now(), now() + interval '1 day', 'active', 'platform' from generate_series(1, 5000) g;
insert into promo_uses (promo_id, user_id, order_id, amount)
  select ('c5000000-0000-0000-0000-' || lpad((1 + g % 5000)::text, 12, '0'))::uuid,
         ('c1000000-0000-0000-0000-' || lpad((1 + g % 300)::text, 12, '0'))::uuid,
         ('c3000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, 10 from generate_series(1, 30000) g;
insert into refusals (part_id, customer_id, at)
  select ('c4000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
         ('c1000000-0000-0000-0000-' || lpad((1 + g % 300)::text, 12, '0'))::uuid, now() - (g || ' hours')::interval from generate_series(1, 20000) g;
-- the customer balance: two rows per order, which is what a refund has to read
-- to know what was paid and what has come back (0306)
insert into customer_balance_entries (user_id, amount_piasters, reason, source_kind, source_id, order_id)
  select ('c1000000-0000-0000-0000-' || lpad((1 + g % 300)::text, 12, '0'))::uuid,
         -100,
         case when g % 2 = 0 then 'order_payment' else 'refund_order' end,
         'order',
         ('c6000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid,
         ('c3000000-0000-0000-0000-' || lpad((1 + g % 40000)::text, 12, '0'))::uuid
    from generate_series(1, 80000) g;
insert into alerts (kind, part_id, due_at, fired_at)
  select 'vendor_not_accepted', ('c4000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, now() + (g || ' seconds')::interval,
         case when g % 50 = 0 then null else now() end from generate_series(1, 40000) g;
set local session_replication_role = origin;
analyze;

create temp table perf_failures(name text, detail text);
create or replace function pg_temp.check_plan(p_name text, p_sql text) returns void language plpgsql as $$
declare
  v_plan json;
  r record;
begin
  execute 'explain (format json) ' || p_sql into v_plan;
  -- walk every node, flag Seq Scan on a relation with more than 1000 rows
  for r in
    with recursive nodes(n) as (
      select (v_plan::jsonb -> 0 -> 'Plan')
      union all
      select child from nodes, jsonb_array_elements(coalesce(n -> 'Plans', '[]'::jsonb)) child
    )
    select n ->> 'Relation Name' rel from nodes
     where n ->> 'Node Type' = 'Seq Scan'
       and (select reltuples from pg_class where relname = n ->> 'Relation Name' and relnamespace = 'public'::regnamespace) > 1000
  loop
    insert into perf_failures values (p_name, 'Seq Scan on ' || r.rel);
  end loop;
end $$;

select pg_temp.check_plan('customer order history', $q$select * from orders where customer_id = 'c1000000-0000-0000-0000-000000000007' order by placed_at desc limit 20$q$);
select pg_temp.check_plan('parts of an order', $q$select * from order_parts where order_id = 'c3000000-0000-0000-0000-000000000123'$q$);
select pg_temp.check_plan('vendor inbox by status', $q$select * from order_parts where vendor_id = 'c2000000-0000-0000-0000-000000000003' and status_code = 'placed'$q$);
select pg_temp.check_plan('rider active parts', $q$select * from order_parts where rider_id = 'c1000000-0000-0000-0000-000000000009' and status_code in ('accepted','preparing')$q$);
select pg_temp.check_plan('scheduled release', $q$select * from order_parts where release_at < now() + interval '30 minutes' and status_code = 'placed'$q$);
select pg_temp.check_plan('order timeline', $q$select * from order_events where order_id = 'c3000000-0000-0000-0000-000000000123' order by at$q$);
select pg_temp.check_plan('events of a part', $q$select * from order_events where part_id = 'c4000000-0000-0000-0000-000000000123'$q$);
select pg_temp.check_plan('rider ledger balance', $q$select sum(amount) from ledger_entries where account_type = 'rider' and account_id = 'c1000000-0000-0000-0000-000000000009'$q$);
select pg_temp.check_plan('ledger by order (idempotency)', $q$select 1 from ledger_entries where order_id = 'c3000000-0000-0000-0000-000000000123'$q$);
select pg_temp.check_plan('ledger by part (idempotency)', $q$select 1 from ledger_entries where part_id = 'c4000000-0000-0000-0000-000000000123'$q$);
select pg_temp.check_plan('user notifications', $q$select * from notifications where user_id = 'c1000000-0000-0000-0000-000000000009' order by created_at desc limit 20$q$);
select pg_temp.check_plan('menu of a vendor', $q$select * from items where vendor_id = 'c2000000-0000-0000-0000-000000000003' and is_available$q$);
select pg_temp.check_plan('items of an order part', $q$select * from order_items where part_id = 'c4000000-0000-0000-0000-000000000123'$q$);
select pg_temp.check_plan('promo by code', $q$select * from promos where upper(code) = 'PERF77'$q$);
select pg_temp.check_plan('promo uses by user', $q$select count(*) from promo_uses where promo_id = 'c5000000-0000-0000-0000-000000000077' and user_id = 'c1000000-0000-0000-0000-000000000009'$q$);
select pg_temp.check_plan('promo total uses', $q$select count(*) from promo_uses where promo_id = 'c5000000-0000-0000-0000-000000000077'$q$);
select pg_temp.check_plan('refusals in window', $q$select count(*) from refusals where customer_id = 'c1000000-0000-0000-0000-000000000009' and at >= now() - interval '90 days'$q$);
select pg_temp.check_plan('refusal by part', $q$select 1 from refusals where part_id = 'c4000000-0000-0000-0000-000000000123'$q$);
select pg_temp.check_plan('due alerts', $q$select * from alerts where fired_at is null and due_at <= now() + interval '1 hour'$q$);
select pg_temp.check_plan('alerts of a part', $q$select * from alerts where part_id = 'c4000000-0000-0000-0000-000000000123'$q$);
select pg_temp.check_plan('what an order paid from the balance', $q$select sum(amount_piasters) from customer_balance_entries where order_id = 'c3000000-0000-0000-0000-000000000123' and reason = 'order_payment'$q$);
select pg_temp.check_plan('what a refund has given back on an order', $q$select sum(amount_piasters) from customer_balance_entries where order_id = 'c3000000-0000-0000-0000-000000000123' and reason = 'refund_order'$q$);
select pg_temp.check_plan('scheduled orders', $q$select * from orders where scheduled_for is not null and scheduled_for < now() + interval '3 hours'$q$);

do $$
declare v_list text;
begin
  select string_agg(name || ' (' || detail || ')', '; ' order by name) into v_list from perf_failures;
  if v_list is not null then
    raise exception 'TEST FAILED: sequential scans on big tables: %', v_list;
  end if;
end $$;
rollback;
