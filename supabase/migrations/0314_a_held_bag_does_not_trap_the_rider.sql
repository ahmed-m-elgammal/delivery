-- 0314: a held bag stops counting as work for the rider, and he is told about it.
--
-- The defect, seen on a real order: a flagged customer's order is placed on hold
-- (Q27, 0025: orders.needs_confirmation_call with no call_confirmed_at holds
-- every part of it), and the console still offers "Assign rider" on that order
-- because canAssign (order-actions.ts) only looks at the status. admin_assign_rider
-- (0137) does not skip a held part either, so the bag lands on a rider.
--
-- From then on the rider is stuck with a bag he cannot see:
--   * rider_orders hides a held part (0111:42-45), so his list is empty and the
--     app has nothing to draw;
--   * rider_has_active_part (0090:60-68) counted it anyway, because a held part
--     is not terminal, so set_rider_online (0186:70-73) and rider_end_shift
--     (0188:263-264) refused him with rider:active_part - he could neither go
--     offline nor end his shift, and nothing on his screen said why.
--
-- One change to the predicate: a held part is not work he can do. Nothing can
-- move a held part - the vendor board, the vendor's own reads and the stuck list
-- all skip it (0025, 0058:100,106, 0129:103) and the rider's card is hidden - so
-- counting it as an active delivery was the only place it still counted as one.
-- A held part is also never past pickup: only place_order sets the hold and 0208
-- forbids re-holding an order once it is released, so this cannot free a rider
-- who is carrying food.
--
-- And he is told, because a bag that vanishes without a word is the other half
-- of the same complaint:
--   * a part that becomes held while it is his - or that is handed to him while
--     it is already held - sends one push, status.rider_held. 0149's
--     rider_assigned push is skipped for a held part for the same reason: "a new
--     order is yours" is false while the bag is invisible to him.
--   * when the hold is released (0198) the part is his again and he gets 0149's
--     rider_assigned push, the same words a fresh assignment sends, so the bag
--     reappearing on his card is never silent - unless he is off shift by then,
--     in which case the bag goes back to the pool instead of waiting on a rider
--     who has gone home.
--
-- No money, no ledger, no status: this file writes one predicate and two
-- notifications.

-- A held part is not an unfinished delivery for the rider carrying it.
create or replace function rider_has_active_part(p_rider uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1
      from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where p.rider_id = p_rider
       and not p.is_held
       and not ss.is_terminal
  )
$$;

comment on function rider_has_active_part(uuid) is
  'True while the rider has a part he can still deliver: not finished, and not held (0314). A held part is hidden from him and cannot move, so it is not work he can do and it must not keep him on shift.';

-- One push each way, on the row rather than in the callers, so no path can hand
-- a rider a held bag in silence.
create or replace function rider_push_held() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if tg_op = 'INSERT' then
    -- place_order inserts parts with no rider, so this is the odd fixture or a
    -- future writer; the same rule as the update below
    if new.is_held and new.rider_id is not null then
      insert into notifications (user_id, order_id, part_id, type, text_key)
      values (new.rider_id, new.order_id, new.id, 'rider_held', 'status.rider_held');
    end if;
    return null;
  end if;

  if new.rider_id is null then
    return null;
  end if;

  if new.is_held and (not old.is_held or old.rider_id is distinct from new.rider_id) then
    insert into notifications (user_id, order_id, part_id, type, text_key)
    values (new.rider_id, new.order_id, new.id, 'rider_held', 'status.rider_held');
  elsif not new.is_held and old.is_held then
    -- Released. The bag is his again only if he is still on shift. A rider who
    -- went offline or ended his shift while it was held - which this file is what
    -- lets him do - is not going to ride for it, and leaving it on his name keeps
    -- the bag out of the pool for everybody: part_waiting_for_rider (0102) wants
    -- a ready part with no rider. Cleared, the bag goes back to the pool, and the
    -- accepted offer row stops counting as one, the shape rider_drop_order (0155)
    -- leaves behind.
    if exists (select 1 from riders r where r.user_id = new.rider_id and r.is_online) then
      -- One assignment push per bag, and one per order on top of that:
      --   * a bag handed to him before it was held already sent "a new order is
      --     yours"; the hold push told him to wait, and the release only tells
      --     him to go again if he was never told it was his;
      --   * and 0149's dedupe still holds - another bag of this order already on
      --     him and not held means he has been told.
      if not exists (select 1 from notifications n
                      where n.part_id = new.id and n.user_id = new.rider_id
                        and n.type = 'rider_assigned')
         and not exists (select 1 from order_parts q
                          where q.order_id = new.order_id and q.id <> new.id
                            and q.rider_id = new.rider_id and not q.is_held) then
        insert into notifications (user_id, order_id, part_id, type, text_key)
        values (new.rider_id, new.order_id, new.id, 'rider_assigned', 'status.rider_assigned');
      end if;
    else
      update order_parts set rider_id = null where id = new.id;
      update dispatch_offers
         set answer = 'declined', answered_at = now()
       where part_id = new.id and answer = 'accepted' and rider_id = new.rider_id;
      -- The record of who had the bag. A rider's own drop writes one (0155);
      -- this is the same event with no hand on it, so it says the release did it
      -- rather than crediting the rider with a tap he never made.
      insert into audit_log (actor_id, action, table_name, row_id, diff)
      values (null, 'rider_released_from_hold', 'order_parts', new.id::text,
              jsonb_build_object('order_id', new.order_id, 'rider_id', new.rider_id));
    end if;
  end if;
  return null;
end $$;

drop trigger if exists order_parts_rider_held_push on order_parts;
create trigger order_parts_rider_held_push
  after update of is_held, rider_id on order_parts
  for each row
  when (new.rider_id is not null)
  execute function rider_push_held();

drop trigger if exists order_parts_rider_held_on_insert on order_parts;
create trigger order_parts_rider_held_on_insert
  after insert on order_parts
  for each row
  when (new.rider_id is not null and new.is_held)
  execute function rider_push_held();

-- 0149's assignment push, unchanged except that a held bag does not send it:
-- that bag is not the rider's to act on until the hold is released, and the
-- release is what sends this push (above).
drop trigger if exists order_parts_rider_assigned_push on order_parts;
create trigger order_parts_rider_assigned_push
  after update of rider_id on order_parts
  for each row
  when (old.rider_id is null and new.rider_id is not null and not new.is_held)
  execute function rider_push_assigned();

revoke execute on function rider_push_held() from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function rider_push_held() from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function rider_push_held() from authenticated;
  end if;
end $grants$;
