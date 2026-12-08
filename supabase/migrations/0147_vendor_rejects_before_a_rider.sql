-- 0147: a vendor may reject a part the system accepted, until a rider is
-- assigned.
--
-- A part whose products all need no preparation is accepted at placement by
-- the system, so a rider can be sent at once (0119). vendor_order_action
-- allowed accept or reject only while a part was at placed (0058), so the
-- moment the system accepted, the vendor lost the reject button: a kitchen
-- that had run out had no route except marking the items unavailable, which
-- leaves the customer's order standing.
--
-- Ali, 8 Dec 2026: "A vendor may reject an auto-accepted order up to the
-- moment a rider is assigned. After assignment he still cannot, admin cancels
-- as today. Before a rider moves it costs nothing; after, it costs him a trip
-- and the customer waits longer."
--
-- So the reject guard is the rider, not the status. A rejection is allowed
-- from placed, accepted, preparing and ready while no part of the order
-- carries a rider_id. From ready_for_pickup it is not: the customer is at the
-- counter. Past ready it is not: an own-rider part is picked_up by then, which
-- is the closest thing to an assignment those orders have.
--
-- What the customer sees is the cancellation the vendor's reject already
-- produced at placed: the part goes to the terminal rejected step, the order's
-- derived status becomes cancelled (0026) and the customer's status
-- notification is written by the same trigger (0047). Nothing new is invented
-- for the customer here, and no money moves, because none was booked.
--
-- Nothing else changes in vendor_order_action: this is 0133's body with the
-- one guard replaced, so the accept path, the second-bag assignment, the
-- audit row and the notification are exactly as they landed.

CREATE OR REPLACE FUNCTION public.vendor_order_action(p_part_id uuid, p_action text, p_prep_min integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_uid uuid := (select auth.uid());
  v_part order_parts%rowtype;
  v_order_id uuid;
  v_status text;
  v_other_rider uuid;
begin
  if v_uid is null then
    raise exception 'vendor_order:not_signed_in' using errcode = 'P0001';
  end if;
  -- an unknown part and someone else's part answer alike: no id probing
  -- The parent order row is locked before the part row. Every order-level
  -- writer (cancel_order, admin_cancel_order, admin_assign_rider) locks them
  -- in that order; locking the part first deadlocked, because the order_events
  -- insert below needs a key share on the order row those callers hold while
  -- they wait for the part row this call holds.
  select order_id into v_order_id from order_parts where id = p_part_id;
  if v_order_id is not null then
    perform 1 from orders where id = v_order_id for update;
  end if;
  select * into v_part from order_parts where id = p_part_id for update;
  if not found or v_part.is_held or not is_vendor_member(v_part.vendor_id) then
    raise exception 'vendor_order:not_your_order' using errcode = 'P0001';
  end if;
  if p_action not in ('accept', 'reject', 'ready',
                      'collected', 'picked_up', 'on_the_way', 'delivered') then
    raise exception 'vendor_order:invalid_action' using errcode = 'P0001';
  end if;

  -- Ali, 8 Dec 2026: a vendor may reject a part the system accepted for him
  -- (0119) up to the moment a rider is assigned to the order. Before that a
  -- rejection costs nobody a trip; after it a rider is already moving, and
  -- admin_cancel_order stays the only route, as it was.
  if p_action = 'accept' and v_part.status_code <> 'placed' then
    raise exception 'vendor_order:not_new' using errcode = 'P0001';
  end if;
  if p_action = 'reject' then
    -- ready is the last step a rejection may come from. Past it the bag is
    -- with somebody: picked_up on an own-rider part, and the platform-rider
    -- case is refused by the assignment check below. ready_for_pickup is out
    -- too, because there the customer is already at the counter.
    if v_part.status_code not in ('placed', 'accepted', 'preparing', 'ready') then
      raise exception 'vendor_order:not_new' using errcode = 'P0001';
    end if;
    -- one order, one rider (0102): a rider on any bag of this order is a
    -- rider already moving on it, so the vendor's window has closed
    if exists (select 1 from order_parts q
                where q.order_id = v_part.order_id and q.rider_id is not null) then
      raise exception 'vendor_order:rider_assigned' using errcode = 'P0001';
    end if;
  end if;
  if p_action = 'ready' and v_part.status_code not in ('accepted', 'preparing') then
    raise exception 'vendor_order:not_preparing' using errcode = 'P0001';
  end if;
  -- the two flows that end at the vendor, and the step each one moves from
  if p_action = 'collected' and v_part.fulfilment <> 'pickup' then
    raise exception 'vendor_order:not_pickup' using errcode = 'P0001';
  end if;
  if p_action in ('picked_up', 'on_the_way', 'delivered')
     and coalesce(v_part.delivery_mode, '') <> 'own_riders' then
    raise exception 'vendor_order:not_own_rider' using errcode = 'P0001';
  end if;
  v_status := case p_action
    when 'collected'  then 'ready_for_pickup'
    when 'picked_up'  then 'ready'
    when 'on_the_way' then 'picked_up'
    when 'delivered'  then 'on_the_way'
  end;
  if v_status is not null and v_part.status_code <> v_status then
    raise exception 'vendor_order:wrong_step' using errcode = 'P0001';
  end if;

  if p_action = 'accept' then
    if p_prep_min is not null and (p_prep_min < 1 or p_prep_min > 240) then
      raise exception 'vendor_order:invalid_prep' using errcode = 'P0001';
    end if;
    if p_prep_min is not null then
      update order_parts set prep_time_min = p_prep_min where id = p_part_id;
    end if;
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
    values (v_part.order_id, p_part_id, 'accepted', v_uid, 'vendor_staff'),
           (v_part.order_id, p_part_id, 'preparing', v_uid, 'vendor_staff');
  elsif p_action = 'reject' then
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
    values (v_part.order_id, p_part_id, 'rejected', v_uid, 'vendor_staff');
  elsif p_action = 'ready' then
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
    values (v_part.order_id, p_part_id,
            case v_part.fulfilment when 'pickup' then 'ready_for_pickup' else 'ready' end,
            v_uid, 'vendor_staff');

    -- A bag that becomes ready on an order a rider already carries goes to that
    -- rider. The order-level pool excludes the whole order for every rider once
    -- any bag of it has one (0121), and the cap counts orders, not bags, so the
    -- second bag of a mixed cart could be taken by nobody but an admin - and
    -- the rule makes that cart the normal case, because the no-prep bag is
    -- claimable at placement. One order, one rider, which 0102 already assumes.
    if v_part.fulfilment = 'delivery' and v_part.delivery_mode = 'platform_riders'
       and v_part.rider_id is null then
      select q.rider_id into v_other_rider
        from order_parts q
        join status_steps ss on ss.flow_code = q.flow_code and ss.code = q.status_code
       where q.order_id = v_part.order_id
         and q.id <> p_part_id
         and q.rider_id is not null
         and not ss.is_terminal
       order by q.id
       limit 1;
      if v_other_rider is not null then
        update order_parts set rider_id = v_other_rider where id = p_part_id;
        -- the offer row rider_claim leaves for a bag it assigns (0109), so the
        -- dispatch figures count this bag as assigned when it went ready
        update dispatch_offers
           set rider_id = v_other_rider, offered_at = now(), answered_at = now()
         where part_id = p_part_id and answer = 'accepted';
        if not found then
          insert into dispatch_offers (part_id, rider_id, answer, answered_at)
          values (p_part_id, v_other_rider, 'accepted', now());
        end if;
        -- its own action: the actor here is the vendor's staff, and a trail
        -- that says rider_claim would credit a rider with a step a vendor took
        insert into audit_log (actor_id, action, table_name, row_id, diff)
        values (v_uid, 'vendor_second_bag', 'order_parts', p_part_id::text,
                jsonb_build_object('order_id', v_part.order_id,
                                   'rider_id', v_other_rider));
        -- and the rider hears it: the bag landed on him with no tap of his, so
        -- this row is the only thing that tells him (0133)
        insert into notifications (user_id, order_id, part_id, type, text_key)
        values (v_other_rider, v_part.order_id, p_part_id, 'rider_second_bag',
                'status.rider_second_bag');
      end if;
    end if;
  else
    -- collected, picked_up, on_the_way, delivered: one step, one event
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
    values (v_part.order_id, p_part_id, p_action, v_uid, 'vendor_staff');
  end if;

  return vendor_card_json(p_part_id);
end;
$function$;
