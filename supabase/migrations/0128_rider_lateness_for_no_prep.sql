-- 0128: rider lateness keeps its clock for a part with nothing to prepare.
--
-- 0125 stopped the vendor metrics counting a system acceptance, which is right,
-- but it also dropped every no-prep part out of rider_late_share and late_share:
-- a metric that quietly disappears is worse than one that is slightly
-- different, and these are the parts this rule sends to a rider at placement.
--
-- Rider lateness now measures ready-to-delivered for a part that needed
-- preparing, and pickup-to-delivered for one that did not. rider_known is the
-- same union, so the share is over the same parts either way. 0125's text is
-- applied and cannot change, so the correction is here.

create or replace function admin_ops_timing(p_period text default '7d')
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_from timestamptz; v_to timestamptz; v_days int;
  v_accept numeric := coalesce(setting_num('late_accept_min'), 5);
  v_late numeric := coalesce(setting_num('late_delivery_min'), 20);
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
             -- only a vendor acceptance: 0119 writes one at placement when
             -- nothing needs preparing, and counting it would read as a
             -- 0-minute acceptance and flatter a vendor's no-prep volume
             min(e.at) filter (where e.status_code = 'accepted'
                                 and e.actor_role is distinct from 'system') as acc,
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
             p.fulfilment = 'delivery'
               and coalesce(ev.rdy, ev.pk) is not null
               and extract(epoch from ev.dl - coalesce(ev.rdy, ev.pk)) / 60 > v_late as rider_late,
             -- Rider lateness keeps ready-to-delivered for a part that needed
             -- preparing and takes pickup-to-delivered for one that did not: a
             -- no-prep part has no ready event, and 0125 dropped it from the
             -- figure, which left rider performance unmeasured for exactly the
             -- orders this rule sends to a rider at placement.
             p.fulfilment = 'delivery'
               and coalesce(ev.rdy, ev.pk) is not null as rider_known,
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
