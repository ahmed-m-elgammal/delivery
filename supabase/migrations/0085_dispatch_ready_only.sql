-- 0085: admin_dispatch_gaps counts a part as waiting for a rider only once it is
-- ready. Before this, the open list took every non-terminal platform-rider part
-- with no rider, so a brand-new placed order (which no rider can carry yet) was
-- listed as waiting since the moment it was placed, and its age was measured
-- from created_at: the dispatch page showed a 68-minute wait for an order the
-- vendor had not accepted.
--
-- Four things change, all in the same direction: the open CTE's predicate moves
-- from "not terminal" to "ready", which is the state where a rider is the one
-- thing missing; by_hour's `unassigned` counts the same ready parts (it used to
-- count every status, so the count and the list under it disagreed); and both
-- clocks that measure a wait, age_min and assign_med_min, are measured from the
-- event that packed the part, the same clock admin_stuck_orders uses, instead of
-- from created_at.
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
      -- for a rider measures the wait and not the vendor's cooking time
      select n.*,
             coalesce((select max(e.at) from order_events e
                        where e.part_id = n.id and e.status_code = 'ready'),
                      n.created_at) as packed_at
        from need n where not n.is_held
    ), hr as (
      select extract(dow from created_at at time zone 'Africa/Cairo')::int as dow,
             extract(hour from created_at at time zone 'Africa/Cairo')::int as hour,
             count(*) as parts,
             count(*) filter (where rider_id is null and status_code = 'ready') as unassigned,
             round((percentile_cont(0.5) within group
                    (order by extract(epoch from offered - packed_at) / 60))::numeric, 1) as assign_med_min
        from live group by 1, 2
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
