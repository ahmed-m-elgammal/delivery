-- 0155: a rider can hand a job back before he picks it up.
--
-- The audit that led here: rider_order_action (0084, 0123) accepts picked_up,
-- on_the_way and delivered, and nothing else. A rider who claimed an order from
-- the pool (0109), or one an admin put on him (0053), has no way out of it. A
-- shop that is shut, a branch across town, a scooter that will not start: his
-- only move is to ring support and wait for an admin to unassign him.
--
-- Ali's rule, 9 Dec 2026: dropping is allowed before pickup only. After pickup
-- the cash is in his hand and the ledger is about to be written, so that stays a
-- support call.
--
-- "Before pickup" is not "at ready". A rider can hold an order at placed,
-- accepted or preparing, because admin_assign_rider (0053) takes any open
-- non-terminal part, and 0133 hands a second bag to the rider already carrying
-- the order. A guard keyed on ready would refuse exactly the case that matters.
-- So the drop opens from placed, accepted, preparing and ready.
--
-- It is refused once any bag he holds on the order is at picked_up or later,
-- and it is refused while any ledger row exists for the order (a bag of it was
-- already delivered, so the fee is written).
--
-- The ledger refusal is the order-level money line: nothing on an order can be
-- handed back once anything on it has been paid or delivered. The status guard
-- is bag-scoped on purpose, because of one case: an admin splitting a second bag
-- onto a second rider while the first is in transit and no ledger row exists
-- yet. Refusing that rider would strand him on a job with no money in it for no
-- gain, and the bag in transit is not his to touch anyway.
--
-- Order-scoped, not bag-scoped: the pool excludes an order with a rider on any
-- of its bags (0121), so dropping one bag of a two-bag order would leave the
-- other bag on a rider for an order nobody can claim, still counting against his
-- cap (0109 counts orders). So one call releases every open bag he holds on the
-- order, in one transaction, or nothing.
--
-- Locks, in the order every other writer uses: the orders row first, then the
-- parts (0123's header says why the other order deadlocked). That is what makes
-- a drop racing a picked_up safe: one waits, and the loser finds the row it
-- expected gone - the bag either goes back to the pool unclaimed or is already
-- moving, never both.
--
-- Nothing here writes money, a status, an order_event or a notification. The
-- cash on a card is computed from the order (0084, 0101), not stored per rider,
-- and the ledger is written at delivered, so a drop has nothing to undo. The
-- customer's tracking is status steps only (rule 6) and a drop is not a status
-- change, so the customer sees nothing. 0149's rider_assigned push fires on
-- null -> rider and not on rider -> null, so the rider is not told about the job
-- he just handed back.
--
-- Two side effects, both chosen:
--   * dispatch_offers: the accepted row that said this rider took the bag is
--     marked declined. Left accepted it would keep feeding the dispatch wait
--     clocks (0085, 0095) and the median offer (0088) with an assignment that
--     did not happen; the metric loses the sample instead of counting a fiction.
--   * the vendor's reject window (0150) reopens on a ready bag, because 0150's
--     guard is the rider and not the status. That is intended: the bag is back
--     on the counter with nobody moving on it, which is the state 0150 exists to
--     let a kitchen back out of.
--
-- Codes, P0001, the rider_order: family (0084): not_signed_in, not_a_rider,
-- not_your_order (unknown bag, someone else's, nothing of this order held, a bag
-- that is held, or one already cancelled or rejected), after_pickup (a bag he
-- holds on this order is picked up or later, or the order has a ledger row),
-- invalid_reason. An unknown bag and someone else's answer alike, so ids cannot
-- be probed.

create or replace function rider_drop_order(p_part_id uuid, p_reason text default null)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
  v_order_id uuid;
  v_parts uuid[];
  v_status text[];
  v_dropped int;
  v_part uuid;
begin
  if v_uid is null then
    raise exception 'rider_order:not_signed_in' using errcode = 'P0001';
  end if;
  if not exists (select 1 from user_roles ur
                  where ur.user_id = v_uid and ur.role = 'rider' and ur.status = 'approved') then
    raise exception 'rider_order:not_a_rider' using errcode = 'P0001';
  end if;
  if v_reason is not null and length(v_reason) > 200 then
    raise exception 'rider_order:invalid_reason' using errcode = 'P0001';
  end if;

  -- the bag the screen is showing names the order; an unknown id answers like
  -- somebody else's
  select p.order_id into v_order_id from order_parts p where p.id = p_part_id;
  if v_order_id is null then
    raise exception 'rider_order:not_your_order' using errcode = 'P0001';
  end if;

  -- the order row first, then the parts: every other writer's order
  perform 1 from orders where id = v_order_id for update;

  -- the platform-rider bags he holds on this order, locked in id order. An
  -- own-rider bag is another side and is never his to drop here.
  select array_agg(x.id order by x.id), array_agg(x.status_code order by x.id)
    into v_parts, v_status
    from (select p.id, p.status_code
            from order_parts p
           where p.order_id = v_order_id
             and p.rider_id = v_uid
             and p.fulfilment = 'delivery'
             and p.delivery_mode = 'platform_riders'
           order by p.id
           for update) x;

  if v_parts is null then
    raise exception 'rider_order:not_your_order' using errcode = 'P0001';
  end if;

  -- the point of no return: the food has left the shop on a bag he holds, or the
  -- ledger has been written for the order. The second is the order-level money
  -- line; the first is bag-scoped on purpose (the header says why)
  if exists (select 1 from unnest(v_status) s
              where s in ('picked_up', 'on_the_way', 'delivered'))
     or exists (select 1 from ledger_entries le where le.order_id = v_order_id) then
    raise exception 'rider_order:after_pickup' using errcode = 'P0001';
  end if;

  -- only a bag that is still open, still on the counter, and still his
  if exists (select 1 from unnest(v_status) s
              where s not in ('placed', 'accepted', 'preparing', 'ready'))
     or exists (select 1 from order_parts p
                 where p.id = any(v_parts) and p.is_held) then
    raise exception 'rider_order:not_your_order' using errcode = 'P0001';
  end if;

  -- one statement, so a bag that moved a microsecond ago makes the whole drop
  -- fail rather than leaving half the order with nobody on it. The rider_id
  -- predicate is not the row count's job: it is there so a writer that reassigns
  -- a bag without taking the order lock first cannot be released by this call
  update order_parts set rider_id = null
   where id = any(v_parts) and rider_id = v_uid;
  get diagnostics v_dropped = row_count;
  if v_dropped <> cardinality(v_parts) then
    raise exception 'rider_order:not_your_order' using errcode = 'P0001';
  end if;

  -- the assignment that did not happen stops counting as one
  update dispatch_offers
     set answer = 'declined', answered_at = now()
   where part_id = any(v_parts) and answer = 'accepted' and rider_id = v_uid;

  -- one row per bag, the shape rider_claim (0109) leaves
  foreach v_part in array v_parts loop
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (v_uid, 'rider_drop', 'order_parts', v_part::text,
            jsonb_build_object('order_id', v_order_id, 'reason', v_reason));
  end loop;

  -- the parts changed, not the order row: touch it so Realtime tells every board
  update orders set updated_at = now() where id = v_order_id;

  return jsonb_build_object(
    'order_id', v_order_id,
    'number', order_code(v_order_id),
    'parts', (select jsonb_agg(x order by x) from unnest(v_parts) x),
    -- whether a bag is back in the pool now, or waits for the kitchen first
    'returned_to_pool', exists (
      select 1 from order_parts p
       where p.id = any(v_parts)
         and part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                    p.rider_id, p.is_held)),
    'server_time', now());
end;
$$;

comment on function rider_drop_order(uuid, text) is
  'A rider hands an order back before pickup: every open platform-rider bag he holds on it goes back to the pool, with no money, status or event written. Refused once any bag he holds is picked up or later, or once the order has a ledger row.';

revoke execute on function rider_drop_order(uuid, text) from public, anon;
grant execute on function rider_drop_order(uuid, text) to authenticated;
