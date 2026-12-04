-- 0070: admin KPI analytics, part 3: growth (spec Q4, Q5, Q12, Q13, Q14).
--
--   admin_promo_effect(period)    platform promo cost against the repeat orders it came with
--   admin_vendor_margin(period)   per vendor: sales, what the vendor is owed, commission, top 3 share
--   admin_customer_trend(period)  new and repeat customers, order value, orders per customer
--
-- Needs 0068 (admin_kpi_range, kpi_order_held, the KPI settings). Same rules as
-- 0068: admin only (guard from 0053), jsonb, Cairo days, orders on hold left out,
-- money in integer piasters, errors admin_orders:* or admin_kpi:invalid_period.
-- "Delivered" is orders.derived_status = 'delivered' (as in admin_overview, 0063)
-- placed inside the period. A delivered part is one whose status step is final
-- and normal, so a pickup collected counts.
--
-- Promo cost is read from orders.discount_total, not from the ledger's
-- promo_cost: the ledger writes that only on the delivery path, so pickup and
-- own-rider promo orders would be missing. The repeat figures are a
-- correlation, not proof that the promo caused the next order.

-- Q4 -----------------------------------------------------------------------------
create or replace function admin_promo_effect(p_period text default '30d') returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_from timestamptz; v_to timestamptz;
  v_win int := coalesce(setting_num('promo_repeat_window_days'), 30)::int;
  v_out jsonb;
begin
  perform admin_orders_guard();
  select r.from_at, r.to_at into v_from, v_to from admin_kpi_range(p_period) r;

  with d as (
    select o.id, o.customer_id, o.placed_at, o.promo_id, o.discount_total
      from orders o
     where o.derived_status = 'delivered' and not kpi_order_held(o.id)
  ), po as (
    select d.* from d join promos p on p.id = d.promo_id and p.funded_by = 'platform'
     where d.placed_at >= v_from and d.placed_at <= v_to
  ), anchor_promo as (
    select distinct on (po.promo_id, po.customer_id) po.promo_id, po.customer_id, po.id, po.placed_at
      from po order by po.promo_id, po.customer_id, po.placed_at, po.id
  ), anchor_all as (
    select distinct on (po.customer_id) po.customer_id, po.id, po.placed_at
      from po order by po.customer_id, po.placed_at, po.id
  ), anchor_base as (
    select distinct on (d.customer_id) d.customer_id, d.id, d.placed_at
      from d
     where d.placed_at >= v_from and d.placed_at <= v_to
       and not exists (select 1 from d x where x.customer_id = d.customer_id and x.promo_id is not null
                          and x.placed_at >= v_from and x.placed_at <= v_to)
     order by d.customer_id, d.placed_at, d.id
  ), nxt as (
    -- later delivered orders of the same customer inside the window
    select a.customer_id, a.id as anchor_id, count(l.id) as later
      from (select customer_id, id, placed_at from anchor_all
            union select customer_id, id, placed_at from anchor_base
            union select customer_id, id, placed_at from anchor_promo) a
      left join d l on l.customer_id = a.customer_id and l.id <> a.id
                   and l.placed_at > a.placed_at
                   and l.placed_at <= a.placed_at + make_interval(days => v_win)
     group by a.customer_id, a.id
  ), per_promo as (
    select p.id as promo_id, p.code,
           (select count(*) from po where po.promo_id = p.id) as uses,
           (select coalesce(sum(po.discount_total), 0) from po where po.promo_id = p.id)::bigint as cost,
           count(ap.customer_id) as customers,
           count(*) filter (where n.later > 0) as repeat_customers,
           coalesce(sum(n.later), 0)::bigint as orders_after
      from promos p
      join anchor_promo ap on ap.promo_id = p.id
      join nxt n on n.customer_id = ap.customer_id and n.anchor_id = ap.id
     group by p.id, p.code
  ), pct as (
    select round(100.0 * count(*) filter (where n.later > 0) / nullif(count(*), 0), 1) as rate,
           count(*) as customers,
           count(*) filter (where a.placed_at + make_interval(days => v_win) > now()) as open_window
      from anchor_all a join nxt n on n.customer_id = a.customer_id and n.anchor_id = a.id
  ), base as (
    select round(100.0 * count(*) filter (where n.later > 0) / nullif(count(*), 0), 1) as rate,
           count(*) as customers
      from anchor_base a join nxt n on n.customer_id = a.customer_id and n.anchor_id = a.id
  ), base_rate as (select rate from base)
  select jsonb_build_object(
    'period', p_period, 'window_days', v_win,
    'promos', coalesce((select jsonb_agg(jsonb_build_object(
        'promo_id', pp.promo_id, 'code', pp.code, 'uses', pp.uses, 'cost_piasters', pp.cost,
        'customers', pp.customers, 'orders_after', pp.orders_after,
        'repeat_customers', pp.repeat_customers,
        'repeat_rate', round(100.0 * pp.repeat_customers / nullif(pp.customers, 0), 1),
        'baseline_repeat_rate', (select rate from base_rate)) order by pp.cost desc, pp.code)
        from (select * from per_promo order by cost desc, code limit 200) pp), '[]'::jsonb),
    'total', jsonb_build_object(
        'cost', (select coalesce(sum(discount_total), 0)::bigint from po),
        'uses', (select count(*) from po),
        'customers', (select customers from pct),
        'repeat_rate', (select rate from pct),
        'open_window_customers', (select open_window from pct),
        'baseline_customers', (select customers from base),
        'baseline_repeat_rate', (select rate from base)))
    into v_out;
  return v_out;
end $$;
revoke execute on function admin_promo_effect(text) from public, anon;
grant execute on function admin_promo_effect(text) to authenticated;

-- Q5, Q14 --------------------------------------------------------------------------
create or replace function admin_vendor_margin(p_period text default '30d') returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_from timestamptz; v_to timestamptz; v_out jsonb;
begin
  perform admin_orders_guard();
  select r.from_at, r.to_at into v_from, v_to from admin_kpi_range(p_period) r;

  with dp as (
    -- delivered parts of delivered orders in the period
    select p.id, p.order_id, p.vendor_id, p.items_total, p.vendor_discount, p.promo_discount,
           p.delivery_fee_step
      from order_parts p
      join orders o on o.id = p.order_id
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where o.derived_status = 'delivered' and not kpi_order_held(o.id)
       and o.placed_at >= v_from and o.placed_at <= v_to
       and ss.is_terminal and ss.kind = 'normal'
  ), fee as (
    -- the commission booked on the delivery of each order, and the fee steps it is split by
    select dp.order_id,
           (select coalesce(sum(le.amount), 0) from ledger_entries le
             where le.order_id = dp.order_id and le.entry_type = 'platform_fee'
               and le.account_type = 'platform' and le.part_id is null) as commission,
           sum(dp.delivery_fee_step) as steps
      from dp group by dp.order_id
  ), alloc as (
    select dp.vendor_id, dp.items_total, dp.vendor_discount, dp.promo_discount,
           case when f.steps > 0 then f.commission::numeric * dp.delivery_fee_step / f.steps else 0 end as commission
      from dp join fee f on f.order_id = dp.order_id
  ), refused as (
    select le.account_id as vendor_id, sum(le.amount)::bigint as paid
      from ledger_entries le
     where le.account_type = 'vendor' and le.entry_type = 'refusal_food_due'
       and le.created_at >= v_from and le.created_at <= v_to
       and not (le.order_id is not null and kpi_order_held(le.order_id))
     group by le.account_id
  ), per as (
    select v.id as vendor_id, v.name, v.slug,
           coalesce(sum(a.items_total), 0)::bigint as gmv,
           coalesce(sum(a.vendor_discount), 0)::bigint as vendor_discount,
           coalesce(sum(a.promo_discount), 0)::bigint as promo_discount,
           round(coalesce(sum(a.commission), 0))::bigint as commission,
           coalesce(max(r.paid), 0)::bigint as refusal_paid
      from vendors v
      left join alloc a on a.vendor_id = v.id
      left join refused r on r.vendor_id = v.id
     group by v.id, v.name, v.slug
    having coalesce(sum(a.items_total), 0) > 0 or coalesce(max(r.paid), 0) > 0
  ), ranked as (
    select per.*, row_number() over (order by gmv desc, slug) as rk,
           sum(gmv) over () as tot_gmv, sum(commission) over () as tot_commission
      from per
  )
  select jsonb_build_object(
    'period', p_period,
    'vendors', coalesce((select jsonb_agg(jsonb_build_object(
        'vendor_id', vendor_id, 'name', name, 'gmv', gmv, 'vendor_discount', vendor_discount,
        'promo_discount', promo_discount, 'payable', gmv - vendor_discount,
        'refusal_food_paid', refusal_paid, 'commission_allocated', commission,
        'platform_margin', commission - promo_discount) order by gmv desc, slug)
        from (select * from ranked order by rk limit 300) x), '[]'::jsonb),
    'top3', jsonb_build_object(
      'vendors', coalesce((select jsonb_agg(jsonb_build_object(
          'vendor_id', vendor_id, 'name', name, 'gmv', gmv, 'commission_allocated', commission)
          order by rk) from ranked where rk <= 3), '[]'::jsonb),
      'gmv_share', (select round(100.0 * sum(gmv) / nullif(max(tot_gmv), 0), 1) from ranked where rk <= 3),
      'revenue_share', (select round(100.0 * sum(commission) / nullif(max(tot_commission), 0), 1) from ranked where rk <= 3),
      'rest_gmv_share', (select round(100.0 * sum(gmv) / nullif(max(tot_gmv), 0), 1) from ranked where rk > 3),
      'rest_revenue_share', (select round(100.0 * sum(commission) / nullif(max(tot_commission), 0), 1) from ranked where rk > 3)))
    into v_out;
  return v_out;
end $$;
revoke execute on function admin_vendor_margin(text) from public, anon;
grant execute on function admin_vendor_margin(text) to authenticated;

-- Q12, Q13 -------------------------------------------------------------------------
create or replace function admin_customer_trend(p_period text default '30d') returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_from timestamptz; v_to timestamptz; v_days int; v_first date;
  v_by_day jsonb; v_totals jsonb;
begin
  perform admin_orders_guard();
  select r.from_at, r.to_at, r.days into v_from, v_to, v_days from admin_kpi_range(p_period) r;
  v_first := (v_from at time zone 'Africa/Cairo')::date;

  with d as (
    select o.id, o.customer_id, o.placed_at, o.items_total, o.total_payable,
           row_number() over (partition by o.customer_id order by o.placed_at, o.id) as rn,
           lead(o.placed_at) over (partition by o.customer_id order by o.placed_at, o.id) as next_at
      from orders o
     where o.derived_status = 'delivered' and not kpi_order_held(o.id)
  ), p as (
    select d.*, (d.placed_at at time zone 'Africa/Cairo')::date as day
      from d where d.placed_at >= v_from and d.placed_at <= v_to
  )
  select
    coalesce((select jsonb_agg(jsonb_build_object(
        'day', g.day, 'orders', coalesce(x.orders, 0), 'customers', coalesce(x.customers, 0),
        'new_customers', coalesce(x.new_customers, 0), 'repeat_orders', coalesce(x.repeat_orders, 0),
        'aov', coalesce(x.aov, 0), 'aov_with_fee', coalesce(x.aov_fee, 0),
        'orders_per_active', coalesce(x.per_active, 0)) order by g.day desc)
      from (select (v_first + n)::date as day from generate_series(0, v_days - 1) n) g
      left join (
        select day, count(*) as orders, count(distinct customer_id) as customers,
               count(*) filter (where rn = 1) as new_customers,
               count(*) filter (where rn > 1) as repeat_orders,
               round(sum(items_total)::numeric / count(*))::bigint as aov,
               round(sum(total_payable)::numeric / count(*))::bigint as aov_fee,
               round(count(*)::numeric / count(distinct customer_id), 2) as per_active
          from p group by day) x on x.day = g.day), '[]'::jsonb),
    (select jsonb_build_object(
        'orders', count(*), 'customers', count(distinct customer_id),
        'new', count(*) filter (where rn = 1), 'repeat', count(*) filter (where rn > 1),
        'repeat_rate_30d', round(100.0 * count(*) filter (where rn = 1 and next_at <= placed_at + interval '30 days')
                                  / nullif(count(*) filter (where rn = 1), 0), 1),
        'repeat_rate_60d', round(100.0 * count(*) filter (where rn = 1 and next_at <= placed_at + interval '60 days')
                                  / nullif(count(*) filter (where rn = 1), 0), 1),
        'new_open_30d', count(*) filter (where rn = 1 and placed_at + interval '30 days' > now()),
        'aov', coalesce(round(sum(items_total)::numeric / nullif(count(*), 0))::bigint, 0),
        'aov_with_fee', coalesce(round(sum(total_payable)::numeric / nullif(count(*), 0))::bigint, 0),
        'orders_per_active', coalesce(round(count(*)::numeric / nullif(count(distinct customer_id), 0), 2), 0))
      from p)
    into v_by_day, v_totals;

  return jsonb_build_object('period', p_period, 'by_day', v_by_day, 'totals', v_totals);
end $$;
revoke execute on function admin_customer_trend(text) from public, anon;
grant execute on function admin_customer_trend(text) to authenticated;
