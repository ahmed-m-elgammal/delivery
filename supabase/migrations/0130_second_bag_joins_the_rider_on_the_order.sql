-- 0130: the second bag of a mixed cart goes to the rider already on the order.
--
-- The rule makes a mixed cart the normal case, not the exception. A part with
-- nothing to prepare is accepted and claimable at placement (0119, 0121), so a
-- rider takes it while the kitchen still has the other bag; when that bag goes
-- ready nobody can take it. The pool drops an order that already has a rider on
-- any of its bags (0121), so it reaches no other rider, and the rider holding
-- the first bag cannot claim it because rider_max_active_claims counts orders,
-- not bags, and they are already at one.
--
-- Smallest fix, and why it is this one: the assignment happens where the bag
-- becomes dispatchable, in the vendor's ready step, and the rider needs no new
-- screen, no new tap and no second claim. The alternative - letting that rider
-- claim again at the cap - also needs the pool to show them an order it excludes
-- for everyone else and a card that says "a second bag is ready", which is a
-- payload change, a screen change and a new pool question for the same outcome.
-- Raising rider_max_active_claims is not the fix: it changes every rider's
-- workload to cover one case.
--
-- The bag joins the rider who still has an open bag of the order, not one who
-- has already delivered it: a rider who finished and went offline is not the
-- rider on this order any more, and a kitchen that readies the second bag
-- afterwards must not hand it to him.
--
-- What it does not do: it assigns to the rider already on the order whoever that
-- is, without asking whether they are still online or how many orders they hold.
-- The order is already theirs and the bag cannot go to anybody else, so handing
-- it to them is the only answer that keeps one order with one rider; if they
-- cannot take it, admin_stuck_orders flags the bag on the assigned limit with
-- their name, and an admin reassigns it.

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

  if p_action in ('accept', 'reject') and v_part.status_code <> 'placed' then
    raise exception 'vendor_order:not_new' using errcode = 'P0001';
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
