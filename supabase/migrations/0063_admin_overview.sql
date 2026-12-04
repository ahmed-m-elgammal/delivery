-- 0063: the admin overview as one server-side aggregate, one row per Cairo
-- day (docs/dashboard-realtime.md: the screen never reads order rows). The
-- figures follow rules-v1 section 3: income is the commission on the delivery
-- fee of delivered orders that platform riders carried. Pickup and own-rider
-- orders add no fee and no income. Vendors are owed food only. Commission is
-- rounded to the nearest piaster, half up, once per order, from the percent
-- the order was placed with (its settings snapshot), else today's setting.
create or replace function admin_overview(p_days int default 7)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_days int := least(greatest(coalesce(p_days, 7), 1), 90);
  v_today date := (now() at time zone 'Africa/Cairo')::date;
  v_pct numeric := coalesce(setting_num('commission_pct'), 25);
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'commission_pct', v_pct,
    'today', v_today,
    'days', (
      with per_order as (
        select (o.placed_at at time zone 'Africa/Cairo')::date as day,
               case when o.derived_status = 'delivered' then 'delivered'
                    when o.derived_status in ('cancelled', 'refused') then 'lost'
                    else 'open' end as bucket,
               o.items_total, o.delivery_fee_total,
               exists (select 1 from order_parts p
                       where p.order_id = o.id and p.fulfilment = 'delivery'
                         and p.delivery_mode = 'platform_riders') as platform_fee,
               coalesce((o.settings_snapshot ->> 'commission_pct')::numeric, v_pct) as pct
        from orders o
        where o.placed_at >= ((v_today - (v_days - 1)) at time zone 'Africa/Cairo')
      )
      select coalesce(jsonb_agg(jsonb_build_object(
        'day', d.day,
        'placed', coalesce(x.placed, 0),
        'open', coalesce(x.open, 0),
        'delivered', coalesce(x.delivered, 0),
        'lost', coalesce(x.lost, 0),
        'sales', coalesce(x.sales, 0),
        'fees', coalesce(x.fees, 0),
        'income', coalesce(x.income, 0)) order by d.day desc), '[]'::jsonb)
      from generate_series(v_today - (v_days - 1), v_today, interval '1 day') as g(day_ts)
      cross join lateral (select g.day_ts::date as day) d
      left join (
        select day,
               count(*) as placed,
               count(*) filter (where bucket = 'open') as open,
               count(*) filter (where bucket = 'delivered') as delivered,
               count(*) filter (where bucket = 'lost') as lost,
               coalesce(sum(items_total) filter (where bucket = 'delivered'), 0) as sales,
               coalesce(sum(delivery_fee_total) filter (where bucket = 'delivered' and platform_fee), 0) as fees,
               coalesce(sum(round(delivery_fee_total * pct / 100)) filter (where bucket = 'delivered' and platform_fee), 0) as income
        from per_order group by day) x on x.day = d.day
    ));
end $$;

revoke execute on function admin_overview(int) from public, anon;
grant execute on function admin_overview(int) to authenticated;
