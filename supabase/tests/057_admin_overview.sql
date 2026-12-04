-- 0063: admin_overview. Counts today's figures before and after inserting
-- known orders, so shared data does not matter, and checks the deltas. Admin
-- only. Rolls back; fixed ids; helper dropped.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fda00000-0000-4000-8000-000000000001'),
  ('fda00000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fda00000-0000-4000-8000-000000000001', 'google', true, 'T57 Admin', '01000000571'),
  ('fda00000-0000-4000-8000-000000000002', 'google', true, 'T57 Customer', '01000000572');
insert into user_roles (user_id, role, status) values
  ('fda00000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fda10000-0000-4000-8000-00000000000a', 'restaurant', 't57-a', '{"ar": "أ", "en": "A"}', 'active');

create or replace function t_fails_057(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_057(text, text) to authenticated;

create temp table t57 (k text primary key, j jsonb);
grant all on t57 to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda00000-0000-4000-8000-000000000002"}', false);
select t_assert(t_fails_057($q$select admin_overview(7)$q$, '42501'), 'a customer cannot read the overview');

select set_config('request.jwt.claims', '{"sub":"fda00000-0000-4000-8000-000000000001"}', false);
insert into t57 select 'before', admin_overview(7);
select t_assert(jsonb_array_length((select j -> 'days' from t57 where k = 'before')) = 7, 'seven days, zeros included');

reset role;
-- A delivered by platform riders (fee 3750, 20 percent: income 750), B delivered by own riders,
-- C cancelled, D still open, E delivered pickup
insert into orders (id, customer_id, address_line, address_phone, needs_confirmation_call, items_total, delivery_fee_total, derived_status, settings_snapshot) values
  ('fda30000-0000-4000-8000-000000000001', 'fda00000-0000-4000-8000-000000000002', 'St', '01099999991', false, 20000, 3750, 'delivered', '{"commission_pct": 20}'),
  ('fda30000-0000-4000-8000-000000000002', 'fda00000-0000-4000-8000-000000000002', 'St', '01099999992', false, 10000, 2500, 'delivered', '{"commission_pct": 20}'),
  ('fda30000-0000-4000-8000-000000000003', 'fda00000-0000-4000-8000-000000000002', 'St', '01099999993', false, 7000, 2500, 'cancelled', '{"commission_pct": 20}'),
  ('fda30000-0000-4000-8000-000000000004', 'fda00000-0000-4000-8000-000000000002', 'St', '01099999994', false, 6000, 2500, 'placed', '{"commission_pct": 20}'),
  ('fda30000-0000-4000-8000-000000000005', 'fda00000-0000-4000-8000-000000000002', null, null, false, 5000, 0, 'delivered', '{"commission_pct": 20}');
insert into order_parts (id, order_id, vendor_id, fulfilment, delivery_mode, flow_code, status_code, items_total) values
  ('fda40000-0000-4000-8000-000000000001', 'fda30000-0000-4000-8000-000000000001', 'fda10000-0000-4000-8000-00000000000a', 'delivery', 'platform_riders', 'delivery_platform', 'delivered', 20000),
  ('fda40000-0000-4000-8000-000000000002', 'fda30000-0000-4000-8000-000000000002', 'fda10000-0000-4000-8000-00000000000a', 'delivery', 'own_riders', 'delivery_own_rider', 'delivered', 10000),
  ('fda40000-0000-4000-8000-000000000003', 'fda30000-0000-4000-8000-000000000003', 'fda10000-0000-4000-8000-00000000000a', 'delivery', 'platform_riders', 'delivery_platform', 'cancelled', 7000),
  ('fda40000-0000-4000-8000-000000000004', 'fda30000-0000-4000-8000-000000000004', 'fda10000-0000-4000-8000-00000000000a', 'delivery', 'platform_riders', 'delivery_platform', 'placed', 6000),
  ('fda40000-0000-4000-8000-000000000005', 'fda30000-0000-4000-8000-000000000005', 'fda10000-0000-4000-8000-00000000000a', 'pickup', 'platform_riders', 'pickup', 'delivered', 5000);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fda00000-0000-4000-8000-000000000001"}', false);
insert into t57 select 'after', admin_overview(7);

create temp view t57_delta as
  select (a.d ->> 'placed')::int - (b.d ->> 'placed')::int as placed,
         (a.d ->> 'open')::int - (b.d ->> 'open')::int as open,
         (a.d ->> 'delivered')::int - (b.d ->> 'delivered')::int as delivered,
         (a.d ->> 'lost')::int - (b.d ->> 'lost')::int as lost,
         (a.d ->> 'sales')::bigint - (b.d ->> 'sales')::bigint as sales,
         (a.d ->> 'fees')::bigint - (b.d ->> 'fees')::bigint as fees,
         (a.d ->> 'income')::bigint - (b.d ->> 'income')::bigint as income
  from (select j -> 'days' -> 0 as d from t57 where k = 'after') a,
       (select j -> 'days' -> 0 as d from t57 where k = 'before') b;
grant select on t57_delta to authenticated;

select t_assert((select placed = 5 and open = 1 and delivered = 3 and lost = 1 from t57_delta), 'order counts by bucket');
select t_assert((select sales = 35000 from t57_delta), 'sales are the food of delivered orders');
select t_assert((select fees = 3750 from t57_delta), 'only platform-rider delivery fees count');
select t_assert((select income = 750 from t57_delta), 'income is the commission at the order percent');
select t_assert((select (j -> 'days' -> 0 ->> 'day')::date = (now() at time zone 'Africa/Cairo')::date from t57 where k = 'after'),
  'the newest row is the Cairo day');
select t_assert(not has_function_privilege('anon', 'admin_overview(integer)', 'execute'), 'anon cannot call it');

reset role;
drop function t_fails_057(text, text);
rollback;
