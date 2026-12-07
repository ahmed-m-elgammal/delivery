-- 0125: the vendor metrics count vendor acceptances only (0119).
--
-- admin_ops_timing and admin_vendor_quality took the accepted event with no
-- actor filter. 0119 writes an acceptance at placement, so from then on every
-- no-prep part reads as a vendor acceptance in 0 minutes: accept_med falls,
-- accept_late_share falls, and a vendor improves by selling bottles. The prep
-- and vendor_late figures were fed the same instant, so a part that never
-- needed preparation could count as vendor-late prep too.
--
-- Both now read only acceptances that are not the system's. A no-prep part is
-- left with no accept and no ready time, so it drops out of accept, prep and
-- vendor_late by the same rule that says there was nothing for the vendor to do.
-- Nothing else about the two functions changes.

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
             (select min(e.at) from order_events e where e.part_id = p.id
               and e.status_code = 'accepted' and e.actor_role is distinct from 'system') as acc,
             extract(epoch from (select min(e.at) from order_events e
                                  where e.part_id = p.id and e.status_code = 'accepted'
                                    and e.actor_role is distinct from 'system') - p.created_at) / 60 as accept,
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
