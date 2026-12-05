-- 0089: admin_dispatch_gaps, with the waiting list scoped to the window it is
-- shown inside.
--
-- The list is rendered under a window switch (7 days, 30 days) and was not
-- filtered by it, so a part created before the window and still waiting counted
-- in a number that claimed to be about that window. It is now filtered on the
-- same created_at range as the inflow series.
--
-- This file also carries the function 0088 introduced: no fallback clock for
-- assign_med_min, a backwards wait excluded rather than clamped, and
-- by_hour.unassigned counted from the same open set the list renders. 0088's
-- header describes 0087 instead of itself, which is a defect in a comment; 0088
-- had already been applied when that was found, so the correction belongs here
-- rather than in the applied file. A migration file is frozen the moment a CI
-- run applies it.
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
      select p.id, p.created_at, p.rider_id, p.order_id, p.is_held, p.status_code,
             (select min(d.offered_at) from dispatch_offers d where d.part_id = p.id and d.answer = 'accepted') as offered
        from order_parts p
       where p.fulfilment = 'delivery' and p.delivery_mode = 'platform_riders'
         and p.created_at >= v_from and p.created_at <= v_to
    ), live as (
      -- packed_at is the same clock the open list uses below, so the median wait
      -- for a rider measures the wait and not the vendor's cooking time. No
      -- coalesce to created_at: an unpacked part has no packed-to-assigned wait.
      select n.*,
             (select max(e.at) from order_events e
               where e.part_id = n.id and e.status_code = 'ready') as packed_at
        from need n where not n.is_held
    ), meas as (
      -- the duration the median is taken over, null when there is none to measure
      select l.*,
             case when l.offered is not null and l.packed_at is not null and l.offered >= l.packed_at
                  then extract(epoch from l.offered - l.packed_at) / 60
             end as wait_min
        from live l
    ), hr_in as (
      select extract(dow from created_at at time zone 'Africa/Cairo')::int as dow,
             extract(hour from created_at at time zone 'Africa/Cairo')::int as hour,
             count(*) as parts,
             round((percentile_cont(0.5) within group (order by wait_min))::numeric, 1) as assign_med_min
        from meas group by 1, 2
    ), open as (
      -- the wait is measured from the event that packed the part, the same clock
      -- admin_stuck_orders uses for the same question, so the two screens cannot
      -- answer "how long has this waited" differently
      select p.id, p.order_id, p.vendor_id, p.status_code, p.created_at,
             coalesce((select max(e.at) from order_events e
                        where e.part_id = p.id and e.status_code = p.status_code),
                      p.created_at) as since
        from order_parts p
        join status_steps s on s.flow_code = p.flow_code and s.code = p.status_code
       where p.fulfilment = 'delivery' and p.delivery_mode = 'platform_riders'
         and p.status_code = 'ready'
         and p.rider_id is null and not s.is_terminal and not p.is_held
         and p.created_at >= v_from and p.created_at <= v_to
    ), hr_wait as (
      -- the same set the list renders, grouped by the hour each part became ready
      select extract(dow from since at time zone 'Africa/Cairo')::int as dow,
             extract(hour from since at time zone 'Africa/Cairo')::int as hour,
             count(*) as unassigned
        from open group by 1, 2
    ), hr as (
      select coalesce(i.dow, w.dow) as dow, coalesce(i.hour, w.hour) as hour,
             coalesce(i.parts, 0) as parts,
             i.assign_med_min,
             coalesce(w.unassigned, 0) as unassigned
        from hr_in i
        full join hr_wait w on w.dow = i.dow and w.hour = i.hour
    )
    select jsonb_build_object(
      'period', p_period, 'from_at', v_from, 'to_at', v_to, 'days', v_days, 'as_of', now(),
      'held', (select count(*) from need where is_held),
      'riders_available', null,
      'by_hour', coalesce((select jsonb_agg(to_jsonb(h) order by h.dow, h.hour) from hr h), '[]'::jsonb),
      'unassigned', coalesce((select jsonb_agg(jsonb_build_object('order_code', order_code(o.order_id),
                       'part_id', o.id, 'status', o.status_code, 'vendor', v.name, 'rider', null,
                       'age_min', round((extract(epoch from now() - o.since) / 60)::numeric, 1))
                       order by o.since, o.id)
                        from (select * from open order by since, id limit 200) o
                        join vendors v on v.id = o.vendor_id), '[]'::jsonb))
  );
end $$;
