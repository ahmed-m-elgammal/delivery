-- 0317: an auto-confirmed order announces the outcome, not the two steps nobody
-- took.
--
-- 0315 moves an order of a shop on auto from placed to ready in one commit: the
-- same accepted + preparing pair a vendor's Accept tap writes and the same ready
-- its Ready tap writes, which is the point of it. 0047/0196 hang one customer
-- push on every derived-status change, so that one commit sent the customer
-- "accepted", "being prepared" and "ready" within the same second - three
-- notifications for one decision, two of which nobody made.
--
-- The guard below drops the two intermediate codes when EVERY bag of the order
-- belongs to a shop on auto. A mixed cart, where one shop still has to tap, keeps
-- every push it had: its accepted and preparing are real steps somebody took.
--
-- Everything else is 0196's body verbatim, so this file leaves one definition of
-- the function.

create or replace function enqueue_order_status_notification()
returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_notifies boolean;
  v_key text;
  v_code text;
begin
  -- 0315/0317: an auto shop accepts, starts preparing and marks ready in the
  -- same breath the order lands in, and none of those three steps is a decision
  -- the customer can act on. What they need is the outcome, so the two
  -- intermediate codes say nothing when every bag of the order belongs to a shop
  -- on auto. A mixed cart, where one shop still has to tap, keeps every push.
  if new.derived_status in ('accepted', 'preparing')
     and not exists (select 1 from order_parts p
                       join vendors v on v.id = p.vendor_id
                      where p.order_id = new.id and not v.auto_confirm) then
    return new;
  end if;
  if new.derived_status is distinct from old.derived_status then
    select coalesce(bool_or(ss.notifies), true), min(ss.text_key)
      into v_notifies, v_key
      from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = new.derived_status
     where p.order_id = new.id;

    if not v_notifies then
      return new;
    end if;

    v_code := new.derived_status;
    if v_key is null then
      -- the derived code is not a step of this order's flow: say the step the
      -- bags really reached (a collected pickup), and respect that step's own
      -- notifies switch
      -- the terminal normal step, so an order with one bag collected and one
      -- cancelled is announced as collected rather than as cancelled
      select coalesce(bool_or(ss.notifies), true), min(ss.text_key), min(ss.code)
        into v_notifies, v_key, v_code
        from order_parts p
        join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
       where p.order_id = new.id and ss.is_terminal and ss.kind = 'normal';
      if not v_notifies then
        return new;
      end if;
      v_code := coalesce(v_code, new.derived_status);
      v_key := coalesce(v_key, 'status.' || v_code);
    end if;

    insert into notifications (user_id, order_id, type, status_code, text_key)
    values (new.customer_id, new.id, 'order_status', v_code, v_key);
    return new;
  end if;

  if new.parts_delivered > coalesce(old.parts_delivered, 0) then
    insert into notifications (user_id, order_id, type, status_code, text_key)
    values (new.customer_id, new.id, 'order_status', 'part_delivered',
            'status.part_delivered');
  end if;
  return new;
end;
$$;
