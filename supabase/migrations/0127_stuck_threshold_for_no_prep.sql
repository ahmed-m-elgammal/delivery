-- 0127: a no-prep part is stuck at the ready limit, not the vendor's (0124).
--
-- 0124 bucketed an accepted part with nothing to prepare as waiting on a rider,
-- which is right, but its limit_min still fell through to the vendor branch and
-- timed it with prep_time + grace: the part was flagged at 25 minutes where the
-- ready limit is 15, and the comment beside it said the opposite of the code.
--
-- 0124 is applied and its text cannot change (check_migration_immutability), so
-- the correction is here: the vendor branch now carries the same
-- not part_waiting_for_rider condition the waiting_on branch already had, and a
-- no-prep part reaches the v_ready limit below it. Two comments in 0124 still
-- read as the old behaviour and are superseded by this header:
--   * the one above the open CTE in admin_dispatch_gaps, which says the wait is
--     measured from packing: the clock is the event that made the part
--     dispatchable, which is accepted for a no-prep part;
--   * the one above hr_wait, which says the histogram buckets parts by the hour
--     they went ready; a no-prep part is bucketed by its acceptance.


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
                  -- a no-prep part is not a vendor wait, so it must not borrow
                  -- the vendor's prep allowance either: without this condition
                  -- it was flagged at prep_time + grace instead of v_ready
                  when c.status_code in ('accepted', 'preparing')
                       and not part_waiting_for_rider(c.fulfilment, c.delivery_mode,
                                                      c.status_code, c.rider_id,
                                                      c.is_held, c.needs_preparation)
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
