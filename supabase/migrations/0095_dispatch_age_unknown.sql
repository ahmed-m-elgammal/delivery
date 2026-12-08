-- 0095: a waiting part with no ready event has no wait, and says so.
--
-- 0089's `open` CTE resolved a part at ready with no ready event to
-- `created_at`:
--
--     coalesce((select max(e.at) from order_events e
--                where e.part_id = p.id and e.status_code = p.status_code),
--              p.created_at) as since
--
-- So a part nobody had packed was reported as waiting since the moment it was
-- placed - the clock 0087 exists to remove - and a brand-new unaccepted order
-- could read as waiting for a rider for over an hour. The tile above already
-- answers the same question without the fallback (`live.packed_at`, "an
-- unpacked part has no packed-to-assigned wait"), so this file makes the list
-- agree with the tile instead of with the old fallback.
--
-- Note for whoever reads the ledger in order: 0087's header says the clock moved
-- off created_at. That was true of the primary clock only; the fallback stayed
-- here until 0095, which is how "already fixed on main" was reported twice.
--
-- The two halves get opposite answers, on purpose:
--   * the part stays in the waiting list, because it does need a rider - hiding
--     it would remove the one thing a dispatcher opens the page to see;
--   * its `age_min` is null and the row says the wait is unknown, because a
--     number we cannot measure is worse than no number;
--   * `by_hour.unassigned` drops it, because a chart of unknown values plotted
--     as real ones is a lie with a shape.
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
      -- The wait is measured from the event that packed the part, the same clock
      -- admin_stuck_orders uses for the same question, so the two screens cannot
      -- answer "how long has this waited" differently.
      --
      -- No coalesce to created_at: a part sitting at ready with no ready event
      -- has no wait we can measure, and measuring it from created_at is the
      -- fallback this file removes. 0087's header says the clock moved off
      -- created_at; that is true of the primary clock only, and the fallback
      -- survived here until now. `live.packed_at` above already answers the same
      -- question the same way: an unpacked part has no packed-to-assigned wait.
      select p.id, p.order_id, p.vendor_id, p.status_code, p.created_at,
             (select max(e.at) from order_events e
               where e.part_id = p.id and e.status_code = 'ready') as since
        from order_parts p
        join status_steps s on s.flow_code = p.flow_code and s.code = p.status_code
       where p.fulfilment = 'delivery' and p.delivery_mode = 'platform_riders'
         and p.status_code = 'ready'
         and p.rider_id is null and not s.is_terminal and not p.is_held
         and p.created_at >= v_from and p.created_at <= v_to
    ), hr_wait as (
      -- The same set the list renders, grouped by the hour each part became
      -- ready, minus the parts that never went ready: they have no ready hour,
      -- and bucketing them by their placement hour plots an invented number. The
      -- list still shows them; the histogram is the one place a gap is honest.
      select extract(dow from since at time zone 'Africa/Cairo')::int as dow,
             extract(hour from since at time zone 'Africa/Cairo')::int as hour,
             count(*) as unassigned
        from open where since is not null group by 1, 2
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
                       'age_min', case when o.since is null then null
                                       else round((extract(epoch from now() - o.since) / 60)::numeric, 1) end)
                       order by o.since nulls last, o.id)
                        from (select * from open order by since, id limit 200) o
                        join vendors v on v.id = o.vendor_id), '[]'::jsonb))
  );
end $$;
