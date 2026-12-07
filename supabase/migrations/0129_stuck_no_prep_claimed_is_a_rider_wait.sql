-- 0129: a no-prep part a rider is carrying is a rider wait, not the vendor's (0124, 0127).
--
-- 0124 and 0127 made an accepted part with nothing to prepare a rider wait, but
-- through part_waiting_for_rider, which answers false the moment a rider takes
-- the bag (0121: the part is only "waiting for a rider" while rider_id is null).
-- So a claimed no-prep part fell through to the vendor branch, wore the vendor's
-- prep allowance (prep_time + grace, 25 minutes) and told admin the vendor was
-- running late about a bag the vendor had already handed over.
--
-- The bucket is now decided by the part, not only by the pool question: a
-- delivery part on platform riders, accepted with nothing to prepare, is a rider
-- wait whether or not it has a rider, and it keeps the rider clock - the ready limit
-- while nobody has it, the assigned limit once somebody does, exactly as a ready
-- part is timed. The clock itself is unchanged: admin_stuck_orders measures from
-- the event that set the current status, so a claimed part counts from
-- acceptance, as a claimed ready part counts from ready. Everything else is
-- 0127's body unchanged, and a part that needs preparation is untouched
-- throughout.
--
-- The shape lives in one function, part_awaits_platform_rider: 0126's card guard
-- and 0124's bucket both copied the fulfilment conditions of
-- part_waiting_for_rider by hand, and copying them is how a no-prep pickup or
-- own-rider part gets pointed at dispatch for a bag sitting in a shop with no
-- rider in play. part_waiting_for_rider now reads the same function for its
-- accepted branch, which changes nothing it answers: the helper is exactly the
-- `status = accepted and not coalesce(needs_preparation, true)` case with the
-- fulfilment conditions the caller already had.

-- The one shape this file adds: a part that is on its way to a platform rider
-- because nothing in it needs preparing. Fulfilment is part of it, not a detail
-- a caller is expected to remember: a pickup part waits at the counter and an
-- own-rider part waits for the vendor's own rider, and neither has a platform
-- rider to be late. So is the step: the pool offers accepted parts and nothing
-- else (0121), and a part at preparing is one the vendor has to tap ready, even
-- when it holds nothing to prepare - reachable, because 0119 skips the
-- auto-accept on a held order, so a released no-prep order the vendor accepted
-- sits at preparing.
create or replace function part_awaits_platform_rider(
  p_fulfilment text,
  p_delivery_mode text,
  p_status_code text,
  p_needs_preparation boolean
) returns boolean
language sql immutable as $$
  select p_fulfilment = 'delivery'
     and p_delivery_mode = 'platform_riders'
     and p_status_code = 'accepted'
     and p_needs_preparation is false
$$;

comment on function part_awaits_platform_rider(text, text, text, boolean) is
  'A delivery part on platform riders, accepted because nothing in it needed preparation, waiting for one to take it (0119 accepts it at placement). The shape admin_stuck_orders buckets and the vendor card guards; it never covers a pickup, an own-rider part, or a part at preparing.';

revoke execute on function part_awaits_platform_rider(text, text, text, boolean) from public, anon;
grant execute on function part_awaits_platform_rider(text, text, text, boolean) to authenticated;

-- part_waiting_for_rider restated through it, so the two cannot drift. Same
-- answers as 0121 for every input: for an accepted part the helper reduces to
-- `needs_preparation is false` once the fulfilment conditions the function
-- already checked are applied, which is what `not coalesce(needs_preparation,
-- true)` said.
create or replace function part_waiting_for_rider(
  p_fulfilment text,
  p_delivery_mode text,
  p_status_code text,
  p_rider_id uuid,
  p_is_held boolean,
  p_needs_preparation boolean
) returns boolean
language sql immutable as $$
  select p_fulfilment = 'delivery'
     and p_delivery_mode = 'platform_riders'
     and (p_status_code = 'ready'
          or (p_status_code = 'accepted'
              and part_awaits_platform_rider(p_fulfilment, p_delivery_mode,
                                             p_status_code, p_needs_preparation)))
     and p_rider_id is null
     and not coalesce(p_is_held, false)
$$;

comment on function part_waiting_for_rider(text, text, text, uuid, boolean, boolean) is
  'A delivery part on platform riders with nobody assigned that a rider may take now: ready, or accepted at placement because nothing in it needs preparation (0119). One definition, read by the pool, the claim and the policy.';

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
             -- nothing to prepare is a rider wait even once a rider holds it:
             -- the pool question stops being true at the claim, but the wait
             -- does not move to the vendor, and blaming the vendor for a bag a
             -- rider is carrying is the wrong call to the wrong shop
             case when part_awaits_platform_rider(c.fulfilment, c.delivery_mode,
                                                  c.status_code, c.needs_preparation)
                    then 'rider'
                  when c.status_code in ('placed', 'accepted', 'preparing')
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
                  -- the rider clock, the same one a ready part gets: unclaimed
                  -- is the ready limit, claimed is the assigned limit
                  when part_awaits_platform_rider(c.fulfilment, c.delivery_mode,
                                                  c.status_code, c.needs_preparation)
                    then case when c.rider_id is null then v_ready else v_assigned end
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
