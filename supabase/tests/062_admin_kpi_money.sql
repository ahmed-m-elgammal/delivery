-- 0068: admin KPI money RPCs. Reads the ledger, so every expectation is checked
-- against ledger rows, not against a formula. Rolls back. Ids use the fe68 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) select ('fe680000-0000-4000-8000-0000000000' || n)::uuid
  from (values ('01'),('02'),('11'),('12'),('13'),('14')) v(n);
insert into users (id, auth_provider, profile_complete, display_name, email)
select ('fe680000-0000-4000-8000-0000000000' || n)::uuid, 'google', true, 'U ' || n, 'u' || n || '@kpi68.example'
  from (values ('01'),('02'),('11'),('12'),('13'),('14')) v(n);
insert into user_roles (user_id, role, status) values
  ('fe680000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into riders (user_id) values
  ('fe680000-0000-4000-8000-000000000011'), ('fe680000-0000-4000-8000-000000000012'),
  ('fe680000-0000-4000-8000-000000000013'), ('fe680000-0000-4000-8000-000000000014');
-- earlier tests leave committed ledger rows behind; this one reads whole-ledger
-- totals, so clear them inside this transaction (it rolls back)
alter table ledger_entries disable trigger ledger_entries_append_only;
delete from ledger_entries;
alter table ledger_entries enable trigger ledger_entries_append_only;
-- orders left by earlier tests count in the two figures read from orders: take a baseline
select set_config('request.jwt.claims', '{"sub":"fe680000-0000-4000-8000-000000000001"}', false);
create temporary table kpi_base on commit drop as select admin_revenue('today') as j;
grant select on kpi_base to authenticated;
select set_config('request.jwt.claims', '', false);
insert into vendors (id, type_code, slug, name, status) values
  ('fe681000-0000-4000-8000-00000000000a', 'restaurant', 'kpi68-a', '{"ar": "أ", "en": "A"}', 'active');

-- order 1: delivered by rider 11, 20 percent commission. order 2: same with a promo cost row.
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe683000-0000-4000-8000-000000000001', 'fe680000-0000-4000-8000-000000000002', 8000, 2500, 10500),
  ('{"commission_pct":20}', 'fe683000-0000-4000-8000-000000000002', 'fe680000-0000-4000-8000-000000000002', 5000, 1000, 6000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, delivery_fee_step, rider_id, commission_pct) values
  ('fe684000-0000-4000-8000-000000000001', 'fe683000-0000-4000-8000-000000000001',
   'fe681000-0000-4000-8000-00000000000a', 'delivery_platform', 8000, 2500, 'fe680000-0000-4000-8000-000000000011', 20),
  ('fe684000-0000-4000-8000-000000000002', 'fe683000-0000-4000-8000-000000000002',
   'fe681000-0000-4000-8000-00000000000a', 'delivery_platform', 5000, 1000, 'fe680000-0000-4000-8000-000000000011', 20);
update order_parts set status_code = 'delivered' where id in
  ('fe684000-0000-4000-8000-000000000001', 'fe684000-0000-4000-8000-000000000002');
select record_delivery_ledger('fe683000-0000-4000-8000-000000000001');
select record_delivery_ledger('fe683000-0000-4000-8000-000000000002');
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount, note) values
  ('platform', platform_account_id(), 'fe683000-0000-4000-8000-000000000002', 'promo_cost', -300, 'test');

-- order 3: pickup, delivered, no fee. order 4: own rider, delivered, fee 1500 booked nowhere.
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe683000-0000-4000-8000-000000000003', 'fe680000-0000-4000-8000-000000000002', 2000, 0, 2000),
  ('{"commission_pct":20}', 'fe683000-0000-4000-8000-000000000004', 'fe680000-0000-4000-8000-000000000002', 4000, 1500, 5500);
insert into order_parts (id, order_id, vendor_id, fulfilment, delivery_mode, flow_code, items_total) values
  ('fe684000-0000-4000-8000-000000000003', 'fe683000-0000-4000-8000-000000000003',
   'fe681000-0000-4000-8000-00000000000a', 'pickup', 'platform_riders', 'pickup', 2000),
  ('fe684000-0000-4000-8000-000000000004', 'fe683000-0000-4000-8000-000000000004',
   'fe681000-0000-4000-8000-00000000000a', 'delivery', 'own_riders', 'delivery_own_rider', 4000);
update order_parts set status_code = 'collected' where id = 'fe684000-0000-4000-8000-000000000003';
update order_parts set status_code = 'delivered' where id = 'fe684000-0000-4000-8000-000000000004';
update orders set derived_status = 'delivered' where id = 'fe683000-0000-4000-8000-000000000004';

-- order 5 is on hold: a fee is booked, and no figure may count it
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable,
                    needs_confirmation_call) values
  ('{"commission_pct":20}', 'fe683000-0000-4000-8000-000000000005', 'fe680000-0000-4000-8000-000000000002', 1000, 999, 1999, true);
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount) values
  ('platform', platform_account_id(), 'fe683000-0000-4000-8000-000000000005', 'platform_fee', 999);

-- order 6: refused at the door, rider 12 carried it
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":25}', 'fe683000-0000-4000-8000-000000000006', 'fe680000-0000-4000-8000-000000000002', 3000, 2000, 5000);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, delivery_fee_step, rider_id, commission_pct) values
  ('fe684000-0000-4000-8000-000000000006', 'fe683000-0000-4000-8000-000000000006',
   'fe681000-0000-4000-8000-00000000000a', 'delivery_platform', 3000, 2000, 'fe680000-0000-4000-8000-000000000012', 25);
update order_parts set status_code = 'on_the_way' where id = 'fe684000-0000-4000-8000-000000000006';
-- the refusal money is written by the decision (0213); a bare refusals row no
-- longer writes any, so the writer is called the way the hook calls it
select record_refusal_ledger('fe684000-0000-4000-8000-000000000006');

-- order 7: a fee booked at 00:30 Cairo yesterday. That is the day before in UTC.
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'fe683000-0000-4000-8000-000000000007', 'fe680000-0000-4000-8000-000000000002', 1000, 100, 1100);
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount, created_at) values
  ('platform', platform_account_id(), 'fe683000-0000-4000-8000-000000000007', 'platform_fee', 77,
   (((now() at time zone 'Africa/Cairo')::date - 1)::timestamp + interval '30 minutes') at time zone 'Africa/Cairo');

-- first in, first out: rider 13 took 3000 and 4000 and handed in 3500; rider 14 holds 2000 for 30 hours
insert into ledger_entries (account_type, account_id, entry_type, amount, created_at) values
  ('rider', 'fe680000-0000-4000-8000-000000000013', 'cash_collected', 3000, now() - interval '50 hours'),
  ('rider', 'fe680000-0000-4000-8000-000000000013', 'cash_collected', 4000, now() - interval '10 hours'),
  ('rider', 'fe680000-0000-4000-8000-000000000013', 'settlement', -3500, now() - interval '5 hours'),
  ('rider', 'fe680000-0000-4000-8000-000000000014', 'cash_collected', 2000, now() - interval '30 hours');

create or replace function t_kpi_msg(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_kpi_msg(text) to authenticated;

-- the settings exist with rules
select t_assert((select count(*) from settings where key in ('promo_repeat_window_days', 'late_accept_min',
  'late_prep_grace_min', 'late_delivery_min', 'stuck_placed_min', 'stuck_ready_min', 'stuck_assigned_min',
  'cash_risk_age_hours')) = 8, 'the eight KPI settings exist');
select t_assert((select count(*) from setting_rules where key in ('promo_repeat_window_days', 'late_accept_min',
  'late_prep_grace_min', 'late_delivery_min', 'stuck_placed_min', 'stuck_ready_min', 'stuck_assigned_min',
  'cash_risk_age_hours')) = 8, 'each has a rule, so the Settings screen can edit it');

-- access
select t_assert(not has_function_privilege('anon', 'admin_revenue(text)', 'execute'), 'anon cannot read revenue');
select t_assert(not has_function_privilege('authenticated', 'admin_kpi_range(text)', 'execute'),
  'the range helper is not callable by clients');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe680000-0000-4000-8000-000000000002"}', false);
select t_assert(t_kpi_msg($q$select admin_cash_position()$q$) = 'admin_orders:not_admin', 'a customer cannot read cash');
select t_assert(t_kpi_msg($q$select admin_revenue('7d')$q$) = 'admin_orders:not_admin', 'a customer cannot read revenue');
select t_assert(t_kpi_msg($q$select admin_rider_economics('7d')$q$) = 'admin_orders:not_admin', 'a customer cannot read rider economics');
select set_config('request.jwt.claims', '', false);
select t_assert(t_kpi_msg($q$select admin_revenue('7d')$q$) = 'admin_orders:not_signed_in', 'nobody gets an error, not data');
select set_config('request.jwt.claims', '{"sub":"fe680000-0000-4000-8000-000000000001"}', false);
select t_assert(t_kpi_msg($q$select admin_revenue('year')$q$) = 'admin_kpi:invalid_period', 'an unknown period is refused');
select t_assert(t_kpi_msg($q$select admin_rider_economics(null)$q$) = 'admin_kpi:invalid_period', 'a null period is refused');

-- revenue: today, from the ledger rows
create temporary table kpi_today on commit drop as select admin_revenue('today') as j;
create temporary table kpi_week on commit drop as select admin_revenue('7d') as j;
grant select on kpi_today, kpi_week to authenticated;
select t_assert((select (j ->> 'commission')::bigint from kpi_today) = 500 + 1000 * 20 / 100 + 500,
  'today: commission is the platform_fee of orders 1, 2 and the refusal, not the held order');
select t_assert((select (j ->> 'commission')::bigint from kpi_today)
  = (select sum(amount) from ledger_entries where entry_type = 'platform_fee' and account_type = 'platform'
      and created_at >= (((now() at time zone 'Africa/Cairo')::date)::timestamp at time zone 'Africa/Cairo')
      and order_id <> 'fe683000-0000-4000-8000-000000000005'),
  'today: commission equals the ledger rows');
select t_assert((select (j ->> 'promo_cost')::bigint from kpi_today) = -300, 'the promo cost is the ledger row, negative');
select t_assert((select (j ->> 'net')::bigint from kpi_today) = 900, 'net is commission plus promo cost');
select t_assert((select (j ->> 'refusal_commission')::bigint from kpi_today) = 500, 'the refusal commission is a memo line');
select t_assert((select (j ->> 'own_rider_fees_unrecorded')::bigint from kpi_today) = (select (j ->> 'own_rider_fees_unrecorded')::bigint from kpi_base) + 1500,
  'the own-rider fee is reported, not counted');
select t_assert((select (j ->> 'held')::int from kpi_today) = (select (j ->> 'held')::int from kpi_base) + 1, 'the held order is counted');
select t_assert((select (j ->> 'rider_earnings')::bigint from kpi_today) = 2000 + 800 + 1500, 'rider earnings from the ledger');
select t_assert((select (j ->> 'delivery_fees')::bigint from kpi_today) = 5500,
  'fees are commission plus earnings');
-- the 00:30 Cairo entry belongs to yesterday: not in today, in the 7d day list
select t_assert((select (j ->> 'commission')::bigint from kpi_week) = (select (j ->> 'commission')::bigint from kpi_today) + 77,
  '7d adds yesterday''s fee');
select t_assert((select (d ->> 'commission')::bigint from kpi_week, jsonb_array_elements(j -> 'by_day') d
   where (d ->> 'day')::date = (now() at time zone 'Africa/Cairo')::date - 1) = 77,
  'a 00:30 Cairo fee lands on its Cairo day, not the UTC day before');
select t_assert((select jsonb_array_length(j -> 'by_day') from kpi_week) = 7, '7d has seven day rows, today included');
select t_assert((select jsonb_array_length(admin_revenue('30d') -> 'by_day')) = 30, '30d has thirty day rows');

-- cash position equals the settlement accounts, row for row
create temporary table kpi_cash on commit drop as select admin_cash_position() as j;
create temporary table kpi_acc on commit drop as select admin_settlement_accounts('rider') as j;
grant select on kpi_cash, kpi_acc to authenticated;
select t_assert((select count(*) from kpi_cash c
   cross join jsonb_array_elements(c.j -> 'riders') r
   cross join jsonb_array_elements((select j from kpi_acc)) a
   where a ->> 'account_id' = r ->> 'rider_id'
     and (a ->> 'balance')::bigint <> (r ->> 'balance')::bigint) = 0
  and (select count(*) from kpi_cash c cross join jsonb_array_elements(c.j -> 'riders') r
        cross join jsonb_array_elements((select j from kpi_acc)) a
        where a ->> 'account_id' = r ->> 'rider_id') >= 4,
  'rider balances equal admin_settlement_accounts');
select t_assert((select (r ->> 'balance')::bigint from kpi_cash, jsonb_array_elements(j -> 'riders') r
   where r ->> 'rider_id' = 'fe680000-0000-4000-8000-000000000011') = 13700,
  'rider 11 holds the cash of both orders minus the earnings');
select t_assert((select (r ->> 'age_hours')::numeric from kpi_cash, jsonb_array_elements(j -> 'riders') r
   where r ->> 'rider_id' = 'fe680000-0000-4000-8000-000000000013') between 9.9 and 10.1,
  'rider 13: the 3000 is used up first, so the cash is as old as the 4000 (10 hours)');
select t_assert((select (r ->> 'balance')::bigint from kpi_cash, jsonb_array_elements(j -> 'riders') r
   where r ->> 'rider_id' = 'fe680000-0000-4000-8000-000000000013') = 3500, 'rider 13 holds 3500');
select t_assert((select (j -> 'at_risk' ->> 'rider_cash')::bigint from kpi_cash) = 2000,
  'only rider 14 has held cash past 24 hours');
select t_assert((select (r ->> 'open_parts')::int from kpi_cash, jsonb_array_elements(j -> 'riders') r
   where r ->> 'rider_id' = 'fe680000-0000-4000-8000-000000000012') = 1, 'the open part of rider 12 is listed');
select t_assert((select (j -> 'customers' ->> 'debt')::bigint from kpi_cash)
  = (select sum(amount) from ledger_entries where account_type = 'customer'), 'customer debt is the customer ledger');
select t_assert((select (j -> 'customers' ->> 'count')::int from kpi_cash) = 1, 'one customer owes');
select t_assert((select (j -> 'totals' ->> 'vendor_owed')::bigint from kpi_cash)
  = (select sum(amount) from ledger_entries where account_type = 'vendor'), 'vendors are owed the vendor ledger');
select t_assert((select (j -> 'at_risk' ->> 'total')::bigint from kpi_cash)
  = 2000 + (select sum(amount) from ledger_entries where account_type = 'customer'), 'cash at risk is old rider cash plus debt');

-- rider economics
create temporary table kpi_eco on commit drop as select admin_rider_economics('today') as j;
grant select on kpi_eco to authenticated;
select t_assert((select (r ->> 'deliveries')::int from kpi_eco, jsonb_array_elements(j -> 'riders') r
   where r ->> 'rider_id' = 'fe680000-0000-4000-8000-000000000011') = 2, 'rider 11 delivered two parts');
select t_assert((select (r ->> 'fees_collected')::bigint from kpi_eco, jsonb_array_elements(j -> 'riders') r
   where r ->> 'rider_id' = 'fe680000-0000-4000-8000-000000000011') = 3500, 'rider 11 fees are 2500 plus 1000');
select t_assert((select (r ->> 'earnings')::bigint from kpi_eco, jsonb_array_elements(j -> 'riders') r
   where r ->> 'rider_id' = 'fe680000-0000-4000-8000-000000000011') = 2800, 'rider 11 earned 2000 plus 800');
select t_assert((select (r ->> 'commission')::bigint from kpi_eco, jsonb_array_elements(j -> 'riders') r
   where r ->> 'rider_id' = 'fe680000-0000-4000-8000-000000000011') = 700, 'rider 11 commission is 500 plus 200');
select t_assert((select (r ->> 'avg_fee')::bigint from kpi_eco, jsonb_array_elements(j -> 'riders') r
   where r ->> 'rider_id' = 'fe680000-0000-4000-8000-000000000011') = 1750, 'average fee per delivery');
select t_assert((select (r ->> 'cash_held')::bigint from kpi_eco, jsonb_array_elements(j -> 'riders') r
   where r ->> 'rider_id' = 'fe680000-0000-4000-8000-000000000011')
  = (select (a ->> 'balance')::bigint from kpi_acc, jsonb_array_elements(j) a
      where a ->> 'account_id' = 'fe680000-0000-4000-8000-000000000011'), 'cash held equals the settlement balance');
select t_assert(not exists (select 1 from kpi_eco, jsonb_array_elements(j -> 'riders') r
   where r ->> 'rider_id' in ('fe680000-0000-4000-8000-000000000013', 'fe680000-0000-4000-8000-000000000014')),
  'riders with no deliveries or fees in the period are not listed');

reset role;
rollback;
