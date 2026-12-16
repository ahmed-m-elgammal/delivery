-- 0196: a collected pickup is announced as collected, not as delivered.
--
-- derive_order_status answers 'delivered' whenever every bag reached a terminal
-- normal step (0026:23-24), and a pickup's terminal step is 'collected'. So the
-- order-level status of a collected pickup is 'delivered', which is right for
-- the figures: it did complete, and the overview, the settlements and the
-- filters read it that way. It is wrong for the words the customer is sent.
--
-- enqueue_order_status_notification (0047, 0162) looked the text key up in the
-- parts' own flows for the derived code. The pickup flow has no 'delivered'
-- step, so the lookup found nothing, the default key 'status.delivered' was
-- used, and a customer who walked into the shop and carried their own order out
-- was pushed "Delivered". The app has the words for 'collected' and renders
-- whatever code it is given (push_status_line), so the code the row carries is
-- the whole fix.
--
-- What changes: when the derived code is not a step of the flow the order runs,
-- the row carries the step the bags actually reached instead, with that step's
-- own text key and its own notifies flag - so a step Ali switched off in
-- status_steps stays silent, exactly as the derived-status lookup respects it.
-- Everything else is 0162's: one push per event, the part_delivered branch, the
-- orders row itself (derived_status, parts_delivered) untouched.

create or replace function enqueue_order_status_notification()
returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_notifies boolean;
  v_key text;
  v_code text;
begin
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
