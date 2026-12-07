-- 0133: the rider hears about the second bag when it lands on him.
--
-- 0130 hands the second bag of a mixed cart to the rider already carrying the
-- order, but nothing tells him: the bag appears on his list the next time he
-- looks, and a rider who is walking to the first shop never learns he now owes
-- the second one too. This writes the notification at the moment of the
-- assignment, in the same block that sets rider_id, so a bag that joins nobody
-- tells nobody.
--
-- The row is the only shape a push takes in this repo (0047): it carries no
-- translated words (AGENTS.md rule 2), only the string name the phone resolves
-- in its own language, and the notifications dispatch trigger hands the row to
-- send-push. send-push derives the native name from the key (payload.ts
-- bodyKey: 'status.' is dropped and the rest becomes push_status_<name>), so
-- text_key 'status.rider_second_bag' renders as push_status_rider_second_bag
-- under the shared title push_title_order ("Your order"). The type is
-- 'rider_second_bag' and not 'order_status' on purpose: this is not a change in
-- the order's derived status, and the app must not show it as one.
--
-- The copy, Egyptian under the agreed register (the rider is spoken to):
-- pushStatusRiderSecondBag, "شنطة تانية جاهزة في نفس الطلب", en "Another bag is
-- ready on the same order". It lives in packages/notifications' ARB pair, the
-- generated getters and the four native string files, which a test there keeps
-- equal.
--
-- Nothing else changes in vendor_order_action: this is 0130's body with the one
-- insert added, so the assignment, the offer row and the audit row are exactly
-- as they landed.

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
