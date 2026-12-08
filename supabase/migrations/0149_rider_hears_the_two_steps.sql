-- 0149: a rider hears the two things that need him to move, and nothing else.
--
-- Ali, 8 Dec 2026: "Rider pushes: exactly two per order, the two that need him
-- to move. The order is assigned to him, and the food is ready for pickup.
-- Nothing else pushes; he sees the rest when he opens the app."
--
-- Before this the only push a rider got was 0133's second bag. Both steps he
-- named went out silent: nothing told him an order had become his, and nothing
-- told him the bag he is carrying is packed and waiting.
--
-- Two triggers, because those two steps are written by four different
-- functions (rider_claim, admin_assign_rider, the vendor's ready, and 0133's
-- second bag). Hanging the push on the row rather than on each caller is what
-- makes it impossible for a path to move an order onto a rider and say nothing
-- (AGENTS.md rule 6, the same reason 0047 hangs the customer's push on the
-- order row).
--
--   rider_assigned  order_parts.rider_id goes from null to a rider
--   rider_ready     order_parts.status_code becomes ready with a rider on it
--
-- A bag joining a rider who already carries the order is not a new assignment:
-- 0133 tells him about that bag in its own words at the moment it lands, so
-- this skips it rather than speaking twice. That leaves 0133 in place, which is
-- a known deviation from "exactly two per order": a two-bag order can still
-- send three. Riders were missing the second bag before 0133, and one extra
-- push is the cheaper failure.
--
-- Nothing here writes words (rule 2): the rows carry the string names
-- status.rider_assigned and status.rider_ready, send-push turns those into
-- push_status_rider_assigned and push_status_rider_ready (payload.ts bodyKey),
-- and the phone resolves them in its own language. The 0047 dispatch trigger
-- hands every new notifications row to send-push, so nothing else is wired.

create or replace function rider_push_assigned() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  -- a bag joining an order this rider already carries: 0133's push covers it
  if exists (select 1 from order_parts q
              where q.order_id = new.order_id
                and q.id <> new.id
                and q.rider_id = new.rider_id) then
    return new;
  end if;
  insert into notifications (user_id, order_id, part_id, type, text_key)
  values (new.rider_id, new.order_id, new.id, 'rider_assigned', 'status.rider_assigned');
  return new;
end $$;

drop trigger if exists order_parts_rider_assigned_push on order_parts;
create trigger order_parts_rider_assigned_push
  after update of rider_id on order_parts
  for each row
  when (old.rider_id is null and new.rider_id is not null)
  execute function rider_push_assigned();

create or replace function rider_push_ready() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  insert into notifications (user_id, order_id, part_id, type, text_key)
  values (new.rider_id, new.order_id, new.id, 'rider_ready', 'status.rider_ready');
  return new;
end $$;

drop trigger if exists order_parts_rider_ready_push on order_parts;
create trigger order_parts_rider_ready_push
  after update of status_code on order_parts
  for each row
  when (new.status_code = 'ready'
        and old.status_code is distinct from 'ready'
        and new.rider_id is not null)
  execute function rider_push_ready();

revoke execute on function rider_push_assigned() from public, anon, authenticated;
revoke execute on function rider_push_ready() from public, anon, authenticated;
