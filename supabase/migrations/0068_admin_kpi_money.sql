-- 0068: admin KPI analytics, part 1: money truth (spec: admin KPI analytics, Q1,
-- Q2, Q3, Q8, Q15) and the settings the later KPI parts read.
--
--   admin_kpi_range(period)        internal: Cairo day window for today / 7d / 30d
--   admin_cash_position()          rider cash, vendor payables, customer debt, cash at risk
--   admin_revenue(period)          platform income from the ledger, per day
--   admin_rider_economics(period)  fees, earnings and commission per platform rider
--
-- Every figure reads the ledger, the record of money actually booked, so it
-- equals what admin_settlement_accounts (0059) shows. Never read the columns
-- order_parts.commission_amount or vendor_payable: no migration writes them.
-- Net revenue is the commission (platform_fee) plus promo_cost (stored
-- negative). Own-rider orders book no fee, so their fee is returned as
-- own_rider_fees_unrecorded and is not in net. Orders on hold (a flagged
-- customer not yet called back) are left out of every figure and counted.
-- Periods use Cairo days, the same boundaries as admin_overview (0063).
-- Errors are P0001: admin_orders:not_signed_in / not_admin from the guard
-- (0053), and admin_kpi:invalid_period.

-- settings the KPI parts read (admin-editable through update_settings, 0049) --
insert into settings (key, value, description) values
  ('promo_repeat_window_days', '30', 'Days after a promo order that count as a repeat order'),
  ('late_accept_min', '5',           'Minutes to accept an order before it counts as late'),
  ('late_prep_grace_min', '5',       'Minutes past the vendor prep time before a vendor is late'),
  ('late_delivery_min', '20',        'Minutes from ready to delivered before a delivery is late'),
  ('stuck_placed_min', '2',          'Minutes a placed order waits before it is stuck'),
  ('stuck_ready_min', '15',          'Minutes a ready order waits for a pickup before it is stuck'),
  ('stuck_assigned_min', '20',       'Minutes an assigned order waits to be delivered before it is stuck'),
  ('cash_risk_age_hours', '24',      'Hours a rider has held cash before it counts as at risk')
on conflict (key) do nothing;

insert into setting_rules (key, kind, min_value, max_value, options, nullable) values
  ('promo_repeat_window_days', 'int', 1, 365, null, false),
  ('late_accept_min', 'int', 1, 120, null, false),
  ('late_prep_grace_min', 'int', 0, 120, null, false),
  ('late_delivery_min', 'int', 1, 240, null, false),
  ('stuck_placed_min', 'int', 1, 240, null, false),
  ('stuck_ready_min', 'int', 1, 240, null, false),
  ('stuck_assigned_min', 'int', 1, 480, null, false),
  ('cash_risk_age_hours', 'int', 1, 720, null, false)
on conflict (key) do nothing;

-- the window ----------------------------------------------------------------
create or replace function admin_kpi_range(p_period text)
returns table (from_at timestamptz, to_at timestamptz, days int)
language plpgsql stable set search_path = public, pg_temp as $$
declare
  v_days int;
  v_today date := (now() at time zone 'Africa/Cairo')::date;
begin
  v_days := case p_period when 'today' then 1 when '7d' then 7 when '30d' then 30 end;
  if v_days is null then
    raise exception using errcode = 'P0001', message = 'admin_kpi:invalid_period';
  end if;
  return query select ((v_today - (v_days - 1))::timestamp at time zone 'Africa/Cairo'),
                      now(), v_days;
end $$;
revoke execute on function admin_kpi_range(text) from public, anon, authenticated;

-- an order on hold: a flagged customer's order Ali has not confirmed yet
create or replace function kpi_order_held(p_order_id uuid) returns boolean
language sql stable set search_path = public, pg_temp as $$
  select exists (select 1 from orders where id = p_order_id
                 and needs_confirmation_call and call_confirmed_at is null)
$$;
revoke execute on function kpi_order_held(uuid) from public, anon, authenticated;

-- One balance per account of a type, and when the money it still holds began.
-- First in, first out: the credits (positive entries) are used up oldest first
-- by the reductions (negative entries and settlements), and oldest_at is the
-- first credit that is not used up. No balance above zero gives no oldest_at.
create or replace function kpi_fifo(p_type text)
returns table (account_id uuid, balance bigint, oldest_at timestamptz)
language sql stable set search_path = public, pg_temp as $$
  with e as (
    select le.account_id, le.created_at, le.amount,
           sum(greatest(le.amount, 0)) over (
             partition by le.account_id order by le.created_at, le.id) as credits
      from ledger_entries le
     where le.account_type = p_type and not (le.order_id is not null and kpi_order_held(le.order_id))
  ), t as (
    select e.account_id, sum(e.amount)::bigint as balance, -sum(least(e.amount, 0)) as used
      from e group by e.account_id
  )
  select t.account_id, t.balance,
         case when t.balance > 0
              then (select min(e.created_at) from e
                     where e.account_id = t.account_id and e.amount > 0 and e.credits > t.used)
         end
    from t
$$;
revoke execute on function kpi_fifo(text) from public, anon, authenticated;

-- Q1, Q3, Q15: where the cash is --------------------------------------------
create or replace function admin_cash_position() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_risk_h int := coalesce(setting_num('cash_risk_age_hours'), 24)::int;
  v_riders jsonb;
  v_vendors jsonb;
  v_customers jsonb;
  v_rider_cash bigint;
  v_rider_risk bigint;
  v_vendor_owed bigint;
  v_debt bigint;
begin
  perform admin_orders_guard();

  with f as (select * from kpi_fifo('rider')),
  open_parts as (
    select p.rider_id, count(*) as n from order_parts p
     where p.rider_id is not null
       and not exists (select 1 from status_steps ss
                        where ss.flow_code = p.flow_code and ss.code = p.status_code and ss.is_terminal)
     group by p.rider_id
  ), rows as (
    select r.user_id, u.display_name, u.phone, coalesce(f.balance, 0) as balance, f.oldest_at,
           coalesce(o.n, 0) as open_parts
      from riders r join users u on u.id = r.user_id
      left join f on f.account_id = r.user_id
      left join open_parts o on o.rider_id = r.user_id
     where r.vendor_id is null and (coalesce(f.balance, 0) <> 0 or coalesce(o.n, 0) > 0)
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'rider_id', user_id, 'name', display_name, 'phone', phone, 'balance', balance,
           'oldest_at', oldest_at,
           'age_hours', round(extract(epoch from now() - oldest_at) / 3600.0, 1),
           'open_parts', open_parts) order by balance desc, display_name), '[]'::jsonb),
         coalesce(sum(balance) filter (where balance > 0), 0)::bigint,
         coalesce(sum(balance) filter (where balance > 0
                    and oldest_at < now() - make_interval(hours => v_risk_h)), 0)::bigint
    into v_riders, v_rider_cash, v_rider_risk
    from (select * from rows order by balance desc, display_name limit 300) x;

  with f as (select * from kpi_fifo('vendor'))
  select coalesce(jsonb_agg(jsonb_build_object(
           'vendor_id', v.id, 'name', v.name, 'balance', f.balance, 'oldest_at', f.oldest_at,
           'age_hours', round(extract(epoch from now() - f.oldest_at) / 3600.0, 1))
           order by f.balance desc, v.slug), '[]'::jsonb),
         coalesce(sum(f.balance) filter (where f.balance > 0), 0)::bigint
    into v_vendors, v_vendor_owed
    from f join vendors v on v.id = f.account_id where f.balance <> 0;

  select jsonb_build_object('debt', coalesce(sum(balance), 0)::bigint, 'count', count(*),
                            'oldest_at', min(oldest_at)),
         coalesce(sum(balance), 0)::bigint
    into v_customers, v_debt
    from kpi_fifo('customer') where balance > 0;

  return jsonb_build_object(
    'as_of', now(),
    'riders', v_riders,
    'vendors', v_vendors,
    'customers', v_customers,
    'totals', jsonb_build_object(
      'rider_cash', v_rider_cash, 'vendor_owed', v_vendor_owed, 'customer_debt', v_debt),
    'at_risk', jsonb_build_object(
      'age_hours', v_risk_h, 'rider_cash', v_rider_risk, 'customer_debt', v_debt,
      'total', v_rider_risk + v_debt, 'vendor_owed_memo', v_vendor_owed));
end $$;
revoke execute on function admin_cash_position() from public, anon;
grant execute on function admin_cash_position() to authenticated;

-- Q2: net revenue -------------------------------------------------------------
create or replace function admin_revenue(p_period text default '7d') returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_from timestamptz; v_to timestamptz; v_days int;
  v_first date;
  v_commission bigint; v_promo bigint; v_fees bigint; v_earn bigint; v_refusal bigint;
  v_own bigint; v_held int; v_by_day jsonb;
begin
  perform admin_orders_guard();
  select r.from_at, r.to_at, r.days into v_from, v_to, v_days from admin_kpi_range(p_period) r;
  v_first := (v_from at time zone 'Africa/Cairo')::date;

  with s as (
    select le.* from ledger_entries le
     where le.created_at >= v_from and le.created_at <= v_to
       and le.entry_type in ('platform_fee', 'promo_cost', 'rider_earning')
       and not (le.order_id is not null and kpi_order_held(le.order_id))
  )
  select coalesce(sum(amount) filter (where entry_type = 'platform_fee' and account_type = 'platform'), 0),
         coalesce(sum(amount) filter (where entry_type = 'promo_cost' and account_type = 'platform'), 0),
         coalesce(-sum(amount) filter (where entry_type = 'rider_earning' and account_type = 'rider'), 0),
         coalesce(sum(amount) filter (where entry_type = 'platform_fee' and account_type = 'platform'
                    and exists (select 1 from ledger_entries r
                                 where r.order_id = s.order_id and r.entry_type = 'refusal_fee')), 0)
    into v_commission, v_promo, v_earn, v_refusal from s;
  v_fees := v_commission + v_earn;

  -- own-rider orders: the customer paid a fee and the ledger booked none
  select coalesce(sum(o.delivery_fee_total), 0) into v_own
    from orders o
   where o.placed_at >= v_from and o.placed_at <= v_to and o.derived_status = 'delivered'
     and not kpi_order_held(o.id)
     and exists (select 1 from order_parts p where p.order_id = o.id
                  and p.fulfilment = 'delivery' and p.delivery_mode = 'own_riders')
     and not exists (select 1 from ledger_entries le
                      where le.order_id = o.id and le.entry_type = 'platform_fee');

  select count(*) into v_held from orders o
   where o.placed_at >= v_from and o.placed_at <= v_to and kpi_order_held(o.id);

  select coalesce(jsonb_agg(jsonb_build_object(
           'day', d.day, 'commission', coalesce(x.commission, 0), 'promo_cost', coalesce(x.promo, 0),
           'net', coalesce(x.commission, 0) + coalesce(x.promo, 0)) order by d.day desc), '[]'::jsonb)
    into v_by_day
    from (select (v_first + g)::date as day from generate_series(0, v_days - 1) g) d
    left join (
      select (le.created_at at time zone 'Africa/Cairo')::date as day,
             sum(le.amount) filter (where le.entry_type = 'platform_fee') as commission,
             sum(le.amount) filter (where le.entry_type = 'promo_cost') as promo
        from ledger_entries le
       where le.created_at >= v_from and le.created_at <= v_to and le.account_type = 'platform'
         and le.entry_type in ('platform_fee', 'promo_cost')
         and not (le.order_id is not null and kpi_order_held(le.order_id))
       group by 1) x on x.day = d.day;

  return jsonb_build_object(
    'period', p_period, 'from_at', v_from, 'to_at', v_to,
    'commission', v_commission, 'promo_cost', v_promo, 'net', v_commission + v_promo,
    'delivery_fees', v_fees, 'rider_earnings', v_earn, 'refusal_commission', v_refusal,
    'own_rider_fees_unrecorded', v_own, 'held', v_held, 'by_day', v_by_day);
end $$;
revoke execute on function admin_revenue(text) from public, anon;
grant execute on function admin_revenue(text) to authenticated;

-- Q8: delivery cost against fee, per platform rider -------------------------------
create or replace function admin_rider_economics(p_period text default '7d') returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_from timestamptz; v_to timestamptz; v_rows jsonb;
begin
  perform admin_orders_guard();
  select r.from_at, r.to_at into v_from, v_to from admin_kpi_range(p_period) r;

  with earn as (
    select le.account_id as rider_id, le.order_id, -le.amount as earning,
           coalesce((select sum(pf.amount) from ledger_entries pf
                      where pf.order_id = le.order_id and pf.entry_type = 'platform_fee'
                        and pf.account_type = 'platform'), 0) as commission
      from ledger_entries le
     where le.account_type = 'rider' and le.entry_type = 'rider_earning'
       and le.created_at >= v_from and le.created_at <= v_to
       and not kpi_order_held(le.order_id)
  ), per as (
    select rider_id, count(*) as fee_orders, sum(earning)::bigint as earnings,
           sum(commission)::bigint as commission
      from earn group by rider_id
  ), done as (
    select le.account_id as rider_id, count(distinct le.part_id) as deliveries
      from ledger_entries le
     where le.account_type = 'rider' and le.entry_type = 'cash_collected' and le.part_id is not null
       and le.created_at >= v_from and le.created_at <= v_to
       and not kpi_order_held(le.order_id)
     group by le.account_id
  ), f as (select * from kpi_fifo('rider')),
  rows as (
    select r.user_id, u.display_name, coalesce(d.deliveries, 0) as deliveries,
           coalesce(p.fee_orders, 0) as fee_orders, coalesce(p.earnings, 0) as earnings,
           coalesce(p.commission, 0) as commission, coalesce(f.balance, 0) as cash_held
      from riders r join users u on u.id = r.user_id
      left join per p on p.rider_id = r.user_id
      left join done d on d.rider_id = r.user_id
      left join f on f.account_id = r.user_id
     where r.vendor_id is null and (p.rider_id is not null or d.rider_id is not null)
     order by coalesce(p.earnings, 0) + coalesce(p.commission, 0) desc, u.display_name
     limit 300
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'rider_id', user_id, 'name', display_name, 'deliveries', deliveries,
           'fee_orders', fee_orders, 'fees_collected', earnings + commission,
           'earnings', earnings, 'commission', commission,
           'avg_fee', case when fee_orders > 0 then round((earnings + commission)::numeric / fee_orders)::bigint else 0 end,
           'avg_earning', case when fee_orders > 0 then round(earnings::numeric / fee_orders)::bigint else 0 end,
           'cash_held', cash_held) order by earnings + commission desc, display_name), '[]'::jsonb)
    into v_rows from rows;

  return jsonb_build_object('period', p_period, 'riders', v_rows);
end $$;
revoke execute on function admin_rider_economics(text) from public, anon;
grant execute on function admin_rider_economics(text) to authenticated;
