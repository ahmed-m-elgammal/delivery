-- 0124: the admin screens see a part with nothing to prepare (0121).
--
-- Two admin answers were written when "waiting for a rider" meant "ready":
-- admin_stuck_orders bucketed every accepted part as waiting on the vendor, and
-- admin_dispatch_gaps counted and listed only status ready. A no-prep part is in
-- every rider's pool from placement and on neither screen, so the one shape
-- dispatch must not miss is the one nobody watches.
--
-- Both now ask part_waiting_for_rider, the definition the pool and the claim
-- use. admin_dispatch_gaps keeps 0095's clocks: the wait is measured from the
-- event that made the part dispatchable, and the histogram still plots the hour
-- the part became dispatchable, which for a no-prep part is its acceptance. The
-- median wait is still packing to assignment, so a no-prep part (no packing)
-- does not enter it. A part that needs preparation is unchanged throughout.

create or replace function admin_stuck_orders()
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_placed numeric := coalesce(setting_num('stuck_placed_min'), setting_num('vendor_alert_min'), 2);
  v_ready numeric := coalesce(setting_num('stuck_ready_min'), 15);
  v_assigned numeric := coalesce(setting_num('stuck_assigned_min'), 20);
  v_grace numeric := coalesce(setting_num('late_prep_grace_min'), 5);
begin
  perform admin_orders_guard();
  return (
    with cur as (
      select p.id, p.order_id, p.vendor_id, p.rider_id, p.status_code, p.fulfilment,
             p.delivery_mode, p.is_held, p.created_at, p.prep_time_min,
             p.needs_preparation,
             coalesce((select max(e.at) from order_events e where e.part_id = p.id
                        and e.status_code = p.status_code), p.created_at) as since
        from order_parts p
        join status_steps s on s.flow_code = p.flow_code and s.code = p.status_code
       where not s.is_terminal and not p.is_held
    ), rule as (
      select c.*,
             -- accepted with nothing to prepare is not a vendor wait: the part
             -- is in every rider's pool from placement (0121), so the wait is
             -- dispatch's, measured like a ready part's
             case when c.status_code in ('placed', 'accepted', 'preparing')
                       and not part_waiting_for_rider(c.fulfilment, c.delivery_mode,
                                                      c.status_code, c.rider_id,
                                                      c.is_held, c.needs_preparation)
                    then 'vendor'
                  when c.status_code in ('ready', 'picked_up', 'on_the_way') then 'rider'
                  when c.status_code = 'ready_for_pickup' then 'customer'
                  when part_waiting_for_rider(c.fulfilment, c.delivery_mode, c.status_code,
                                              c.rider_id, c.is_held, c.needs_preparation)
                    then 'rider' end as waiting_on,
             case when c.status_code = 'placed' then v_placed
                  when c.status_code in ('accepted', 'preparing')
                    then coalesce(c.prep_time_min, v_ready) + v_grace
                  when part_waiting_for_rider(c.fulfilment, c.delivery_mode, c.status_code,
                                              c.rider_id, c.is_held, c.needs_preparation)
                    then v_ready
                  -- the catch for a part the vendor carries itself: the shared
                  -- definition is about our riders, and an own-riders part with
                  -- nobody assigned is no less urgent than one of ours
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
      -- The clock is the event that made the part dispatchable: ready for a part
      -- that needed preparation, accepted for one the system accepted at
      -- placement because nothing in it did (0119). A no-prep part has no ready
      -- event and would otherwise have no wait we can measure.
      select p.id, p.order_id, p.vendor_id, p.status_code, p.created_at,
             (select max(e.at) from order_events e
               where e.part_id = p.id
                 and e.status_code in ('ready', 'accepted')) as since
        from order_parts p
        join status_steps s on s.flow_code = p.flow_code and s.code = p.status_code
       where p.fulfilment = 'delivery' and p.delivery_mode = 'platform_riders'
         and part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                    p.rider_id, p.is_held, p.needs_preparation)
         and not s.is_terminal and not p.is_held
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
