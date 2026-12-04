-- 0069: admin KPI analytics, operations (spec Q6 by customer and rider, Q7, Q9,
-- Q10, Q11). Five admin-only reads, each one call and one jsonb:
--   admin_ops_timing      accept, prep, ride and total time, late shares (Q7)
--   admin_vendor_quality  reject rate, admin cancels, acceptance time (Q9)
--   admin_refusal_cost    what refusals cost, by customer or rider (Q6)
--   admin_dispatch_gaps   demand by Cairo hour, unassigned parts (Q10)
--   admin_stuck_orders    parts waiting longer than their step allows (Q11)
-- The period comes from admin_kpi_range (0068): 'today', '7d' or '30d' on Cairo
-- days, an unknown value raises admin_kpi:invalid_period there. Errors from the
-- guard are admin_orders:not_signed_in / not_admin like 0053 and 0065.
--
-- Counting rules (spec section 0). Held parts (order_parts.is_held, the
-- cached flag 0025 keeps) are in no
-- figure and show in the held count. Delivered is a part with a delivered or
-- collected event. Times come
-- from order_events, which is append-only, never from the columns that are not
-- written (commission_amount, vendor_payable, order_items.is_unavailable).
-- Minutes are numeric rounded to one decimal; shares are percent, one decimal.
--
-- Thresholds are settings read with a fallback, so the screens work before an
-- admin sets them (the numbers are Ali's to confirm, see the PR):
--   late_accept_min         3  accept slow: accepted - created is over this
--   late_delivery_min      30  rider late: delivered - ready is over this
--   late_prep_grace_min     5  vendor late: ready - accepted is over prep time + this
--   stuck_placed_min       vendor_alert_min  placed and not accepted
--   stuck_ready_min        10  ready, nobody dispatched, or ready for pickup
--   stuck_assigned_min     10  ready with a rider who has not picked it up
-- A part in accepted or preparing waits on the vendor, so its allowance is the
-- vendor's own prep time plus the grace (the vendor-late rule), not a new
-- setting. Picked up and on the way have no threshold in the spec yet, so they
-- are left out rather than judged by a number nobody agreed to.
-- late_share is any stage late (accept, vendor or rider); vendor_late_share and
-- rider_late_share break it out, and accept_late_share is the acceptance one.
-- A part counts in a share only when the stage it needs was recorded.
-- Not computable today, so returned as null and not guessed: sold_out_lines
-- (nothing writes is_unavailable) and riders_available (shifts is empty).

create or replace function admin_ops_timing(p_period text default '7d')
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_from timestamptz; v_to timestamptz; v_days int;
  v_accept numeric := coalesce(setting_num('late_accept_min'), 3);
  v_late numeric := coalesce(setting_num('late_delivery_min'), 30);
  v_grace numeric := coalesce(setting_num('late_prep_grace_min'), 5);
begin
  perform admin_orders_guard();
  select r.from_at, r.to_at, r.days into v_from, v_to, v_days from admin_kpi_range(p_period) r;
  return (
    with done as (
      select e.part_id, min(e.at) as dl from order_events e
       where e.status_code in ('delivered', 'collected') and e.part_id is not null
         and e.at >= v_from and e.at <= v_to
       group by e.part_id
    ), ev as (
      select d.part_id, d.dl,
             min(e.at) filter (where e.status_code = 'accepted') as acc,
             min(e.at) filter (where e.status_code in ('ready', 'ready_for_pickup')) as rdy,
             min(e.at) filter (where e.status_code = 'picked_up') as pk
        from done d join order_events e on e.part_id = d.part_id
       group by d.part_id, d.dl
    ), st as (
      select p.vendor_id, p.rider_id, (ev.dl at time zone 'Africa/Cairo')::date as day,
             extract(epoch from ev.acc - p.created_at) / 60 as accept,
             extract(epoch from ev.rdy - ev.acc) / 60 as prep,
             extract(epoch from ev.dl - ev.pk) / 60 as ride,
             extract(epoch from ev.dl - o.placed_at) / 60 as total,
             ev.acc is not null and extract(epoch from ev.acc - p.created_at) / 60 > v_accept as accept_late,
             ev.acc is not null as accept_known,
             p.fulfilment = 'delivery' and ev.rdy is not null
               and extract(epoch from ev.dl - ev.rdy) / 60 > v_late as rider_late,
             p.fulfilment = 'delivery' and ev.rdy is not null as rider_known,
             p.prep_time_min is not null and ev.acc is not null and ev.rdy is not null
               and extract(epoch from ev.rdy - ev.acc) / 60 > p.prep_time_min + v_grace as vendor_late,
             p.prep_time_min is not null and ev.acc is not null and ev.rdy is not null as vendor_known
        from ev join order_parts p on p.id = ev.part_id
        join orders o on o.id = p.order_id
       where not p.is_held
    ), agg as (
      select grouping(day, vendor_id, rider_id) as gid, day, vendor_id, rider_id,
             count(*) as delivered,
             round((percentile_cont(0.5) within group (order by accept))::numeric, 1) as accept_med,
             round((percentile_cont(0.9) within group (order by accept))::numeric, 1) as accept_p90,
             round((percentile_cont(0.5) within group (order by prep))::numeric, 1) as prep_med,
             round((percentile_cont(0.9) within group (order by prep))::numeric, 1) as prep_p90,
             round((percentile_cont(0.5) within group (order by ride))::numeric, 1) as ride_med,
             round((percentile_cont(0.9) within group (order by ride))::numeric, 1) as ride_p90,
             round((percentile_cont(0.5) within group (order by total))::numeric, 1) as total_med,
             round((percentile_cont(0.9) within group (order by total))::numeric, 1) as total_p90,
             round(100.0 * count(*) filter (where accept_late or rider_late or vendor_late)
                   / nullif(count(*) filter (where accept_known or rider_known or vendor_known), 0), 1)
               as late_share,
             round(100.0 * count(*) filter (where accept_late)
                   / nullif(count(*) filter (where accept_known), 0), 1) as accept_late_share,
             round(100.0 * count(*) filter (where vendor_late)
                   / nullif(count(*) filter (where vendor_known), 0), 1) as vendor_late_share,
             round(100.0 * count(*) filter (where rider_late)
                   / nullif(count(*) filter (where rider_known), 0), 1) as rider_late_share
        from st
       group by grouping sets ((), (day), (vendor_id), (rider_id))
    )
    select jsonb_build_object(
      'period', p_period, 'from_at', v_from, 'to_at', v_to, 'days', v_days,
      'late_accept_min', v_accept, 'late_delivery_min', v_late,
      'late_prep_grace_min', v_grace,
      'overall', (select to_jsonb(a) - array['gid', 'day', 'vendor_id', 'rider_id'] from agg a where gid = 7),
      'by_day', coalesce((select jsonb_agg(to_jsonb(a) - array['gid', 'vendor_id', 'rider_id'] order by a.day)
                            from agg a where gid = 3), '[]'::jsonb),
      'by_vendor', coalesce((select jsonb_agg(to_jsonb(a) - array['gid', 'day', 'rider_id']
                                              || jsonb_build_object('name', v.name) order by a.delivered desc, a.vendor_id)
                               from agg a join vendors v on v.id = a.vendor_id where gid = 5), '[]'::jsonb),
      'by_rider', coalesce((select jsonb_agg(to_jsonb(a) - array['gid', 'day', 'vendor_id']
                                             || jsonb_build_object('name', u.display_name) order by a.delivered desc, a.rider_id)
                              from agg a join users u on u.id = a.rider_id where gid = 6), '[]'::jsonb))
  );
end $$;

create or replace function admin_vendor_quality(p_period text default '7d')
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_from timestamptz; v_to timestamptz; v_days int;
  v_alert numeric := coalesce(setting_num('vendor_alert_min'), 2);
begin
  perform admin_orders_guard();
  select r.from_at, r.to_at, r.days into v_from, v_to, v_days from admin_kpi_range(p_period) r;
  return (
    with parts as (
      select p.id, p.vendor_id, s.kind, p.order_id, p.is_held,
             (select min(e.at) from order_events e where e.part_id = p.id and e.status_code = 'accepted') as acc,
             extract(epoch from (select min(e.at) from order_events e
                                  where e.part_id = p.id and e.status_code = 'accepted') - p.created_at) / 60 as accept,
             s.kind = 'cancel' and exists (select 1 from order_events e where e.part_id = p.id
                                            and e.status_code = 'cancelled' and e.actor_role = 'admin') as by_admin
        from order_parts p
        join status_steps s on s.flow_code = p.flow_code and s.code = p.status_code
       where p.created_at >= v_from and p.created_at <= v_to
    ), live as (
      select * from parts where not is_held
    ), per as (
      select l.vendor_id, count(*) as parts,
             count(*) filter (where kind = 'reject') as rejected,
             round(100.0 * count(*) filter (where kind = 'reject') / count(*), 1) as reject_rate,
             count(*) filter (where by_admin) as cancelled_by_admin,
             round((percentile_cont(0.5) within group (order by accept))::numeric, 1) as accept_med_min,
             round((percentile_cont(0.9) within group (order by accept))::numeric, 1) as accept_p90_min,
             round(100.0 * count(*) filter (where accept > v_alert)
                   / nullif(count(*) filter (where acc is not null), 0), 1) as over_alert_share
        from live l group by l.vendor_id
    )
    select jsonb_build_object(
      'period', p_period, 'from_at', v_from, 'to_at', v_to, 'days', v_days,
      'vendor_alert_min', v_alert,
      'held', (select count(*) from parts where is_held),
      'vendors', coalesce((select jsonb_agg(to_jsonb(x) - 'vendor_id'
                          || jsonb_build_object('vendor_id', x.vendor_id, 'name', v.name, 'sold_out_lines', null)
                          order by x.parts desc, x.vendor_id)
                             from (select * from per order by parts desc, vendor_id limit 300) x
                             join vendors v on v.id = x.vendor_id), '[]'::jsonb))
  );
end $$;

create or replace function admin_refusal_cost(p_period text default '30d', p_group text default 'customer')
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_from timestamptz; v_to timestamptz; v_days int;
begin
  perform admin_orders_guard();
  if p_group is null or p_group not in ('customer', 'rider') then
    raise exception using errcode = 'P0001', message = 'admin_kpi:invalid_group';
  end if;
  select r.from_at, r.to_at, r.days into v_from, v_to, v_days from admin_kpi_range(p_period) r;
  return (
    with ref as (
      select r.id, r.at, r.customer_id, p.rider_id, p.order_id,
             row_number() over (partition by p.order_id order by r.at, r.id) as rn,
             coalesce((select sum(l.amount) from ledger_entries l where l.part_id = r.part_id
                        and l.account_type = 'customer' and l.entry_type = 'refusal_food_due'), 0) as food,
             coalesce((select sum(l.amount) from ledger_entries l where l.part_id = r.part_id
                        and l.account_type = 'vendor' and l.entry_type = 'refusal_food_due'), 0) as paid
        from refusals r join order_parts p on p.id = r.part_id
       where not p.is_held
    ), pr as (
      -- the delivery fee is charged once per order, on its first refusal
      select f.*, case when f.rn = 1 then coalesce((select sum(l.amount) from ledger_entries l
                 where l.order_id = f.order_id and l.account_type = 'customer'
                   and l.entry_type = 'refusal_fee'), 0) else 0 end as fee
        from ref f where f.at >= v_from and f.at <= v_to
    ), g as (
      select case when p_group = 'customer' then customer_id else rider_id end as key,
             count(*) as count, sum(fee) as fee_debt, sum(food) as food_debt, min(at) as oldest_at
        from pr group by 1
    )
    select jsonb_build_object(
      'period', p_period, 'from_at', v_from, 'to_at', v_to, 'days', v_days, 'group', p_group,
      'total', (select jsonb_build_object('count', count(*), 'fee_debt', coalesce(sum(fee), 0)::bigint,
                         'food_debt', coalesce(sum(food), 0)::bigint, 'paid_to_vendors', coalesce(sum(paid), 0)::bigint)
                  from pr),
      'rows', coalesce((select jsonb_agg(jsonb_build_object('key', x.key, 'name', u.display_name,
                         'count', x.count, 'fee_debt', x.fee_debt, 'food_debt', x.food_debt,
                         'oldest_at', x.oldest_at) order by x.count desc, x.fee_debt + x.food_debt desc, x.key)
                          from (select * from g order by count desc, fee_debt + food_debt desc, key limit 300) x
                          left join users u on u.id = x.key), '[]'::jsonb))
  );
end $$;

create or replace function admin_dispatch_gaps(p_period text default '7d')
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_from timestamptz; v_to timestamptz; v_days int;
begin
  perform admin_orders_guard();
  select r.from_at, r.to_at, r.days into v_from, v_to, v_days from admin_kpi_range(p_period) r;
  return (
    with need as (
      -- parts a platform rider has to carry
      select p.id, p.created_at, p.rider_id, p.order_id, p.is_held,
             (select min(d.offered_at) from dispatch_offers d where d.part_id = p.id and d.answer = 'accepted') as offered
        from order_parts p
       where p.fulfilment = 'delivery' and p.delivery_mode = 'platform_riders'
         and p.created_at >= v_from and p.created_at <= v_to
    ), live as (
      select * from need where not is_held
    ), hr as (
      select extract(dow from created_at at time zone 'Africa/Cairo')::int as dow,
             extract(hour from created_at at time zone 'Africa/Cairo')::int as hour,
             count(*) as parts, count(*) filter (where rider_id is null) as unassigned,
             round((percentile_cont(0.5) within group
                    (order by extract(epoch from offered - created_at) / 60))::numeric, 1) as assign_med_min
        from live group by 1, 2
    ), open as (
      select p.id, p.order_id, p.vendor_id, p.status_code, p.created_at
        from order_parts p
        join status_steps s on s.flow_code = p.flow_code and s.code = p.status_code
       where p.fulfilment = 'delivery' and p.delivery_mode = 'platform_riders'
         and p.rider_id is null and not s.is_terminal and not p.is_held
    )
    select jsonb_build_object(
      'period', p_period, 'from_at', v_from, 'to_at', v_to, 'days', v_days, 'as_of', now(),
      'held', (select count(*) from need where is_held),
      'riders_available', null,
      'by_hour', coalesce((select jsonb_agg(to_jsonb(h) order by h.dow, h.hour) from hr h), '[]'::jsonb),
      'unassigned', coalesce((select jsonb_agg(jsonb_build_object('order_code', order_code(o.order_id),
                       'part_id', o.id, 'status', o.status_code, 'vendor', v.name, 'rider', null,
                       'age_min', round((extract(epoch from now() - o.created_at) / 60)::numeric, 1))
                       order by o.created_at, o.id)
                        from (select * from open order by created_at, id limit 200) o
                        join vendors v on v.id = o.vendor_id), '[]'::jsonb))
  );
end $$;

create or replace function admin_stuck_orders()
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_placed numeric := coalesce(setting_num('stuck_placed_min'), setting_num('vendor_alert_min'), 2);
  v_ready numeric := coalesce(setting_num('stuck_ready_min'), 10);
  v_assigned numeric := coalesce(setting_num('stuck_assigned_min'), 10);
  v_grace numeric := coalesce(setting_num('late_prep_grace_min'), 5);
begin
  perform admin_orders_guard();
  return (
    with cur as (
      select p.id, p.order_id, p.vendor_id, p.rider_id, p.status_code, p.fulfilment,
             p.created_at, p.prep_time_min,
             coalesce((select max(e.at) from order_events e where e.part_id = p.id
                        and e.status_code = p.status_code), p.created_at) as since
        from order_parts p
        join status_steps s on s.flow_code = p.flow_code and s.code = p.status_code
       where not s.is_terminal and not p.is_held
    ), rule as (
      select c.*,
             case when c.status_code in ('placed', 'accepted', 'preparing') then 'vendor'
                  when c.status_code in ('ready', 'picked_up', 'on_the_way') then 'rider'
                  when c.status_code = 'ready_for_pickup' then 'customer' end as waiting_on,
             case when c.status_code = 'placed' then v_placed
                  when c.status_code in ('accepted', 'preparing')
                    then coalesce(c.prep_time_min, v_ready) + v_grace
                  when c.status_code = 'ready' and c.rider_id is null then v_ready
                  when c.status_code = 'ready' then v_assigned
                  when c.status_code = 'ready_for_pickup' then v_ready end as limit_min
        from cur c
    ), late as (
      select r.*, extract(epoch from now() - r.since) / 60 - r.limit_min as over
        from rule r where r.limit_min is not null
    )
    select jsonb_build_object('as_of', now(), 'rows', coalesce((select jsonb_agg(jsonb_build_object(
      'order_code', order_code(l.order_id), 'part_id', l.id, 'status', l.status_code,
      'age_min', round((extract(epoch from now() - l.created_at) / 60)::numeric, 1),
      'stuck_over_min', round(l.over::numeric, 1), 'waiting_on', l.waiting_on,
      'vendor', v.name, 'rider', u.display_name,
      'alert_fired_at', (select max(a.fired_at) from alerts a
                          where a.part_id = l.id and a.kind = 'vendor_not_accepted'))
      order by l.over desc, l.id)
        from (select * from late where over > 0 order by over desc, id limit 300) l
        join vendors v on v.id = l.vendor_id left join users u on u.id = l.rider_id), '[]'::jsonb))
  );
end $$;

revoke execute on function admin_ops_timing(text) from public, anon;
revoke execute on function admin_vendor_quality(text) from public, anon;
revoke execute on function admin_refusal_cost(text, text) from public, anon;
revoke execute on function admin_dispatch_gaps(text) from public, anon;
revoke execute on function admin_stuck_orders() from public, anon;
grant execute on function admin_ops_timing(text) to authenticated;
grant execute on function admin_vendor_quality(text) to authenticated;
grant execute on function admin_refusal_cost(text, text) to authenticated;
grant execute on function admin_dispatch_gaps(text) to authenticated;
grant execute on function admin_stuck_orders() to authenticated;
