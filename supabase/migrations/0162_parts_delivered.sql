-- 0162: the customer is told when the first bag arrives.
--
-- The gap: derive_order_status returns the earliest step among the parts still
-- active (0026:4-40), and a delivered part is terminal, so it leaves that set
-- and the derived code does not move. 0047's trigger fires only on a change of
-- derived_status, so a two-bag order whose first bag was delivered wrote no
-- notification row and sent no push. The customer learned nothing until the
-- second bag landed.
--
-- The fix stays in the status model, as the open-items entry requires: the
-- order row carries how many of its bags are delivered, and the one writer that
-- already speaks to the customer speaks on that too. No new send path, rule 6
-- intact (a push exists only because an order changed state).
--
-- parts_delivered counts bags that reached a terminal normal step, the same
-- test derive_order_status uses for its own count, so the two can never
-- disagree about what "delivered" means. Cancelled and rejected parts are not
-- counted: nothing arrived.
--
-- One push per event, never two for the same write: a change that also finishes
-- the order (the last bag, or a single-bag order) is announced by the status
-- push alone, and the guard for that case lives in
-- enqueue_order_status_notification below. A one-bag order therefore still sends
-- exactly one push, as it did before this migration.

alter table orders
  add column if not exists parts_delivered int not null default 0;

comment on column orders.parts_delivered is
  'How many of the order''s bags reached a terminal normal step (0162). Written with derived_status by apply_order_event; read by the active order card and by the push trigger.';

create or replace function order_parts_delivered(p_order_id uuid) returns int
language sql stable as $$
  select count(*)::int
    from order_parts p
    join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
   where p.order_id = p_order_id
     and ss.is_terminal
     and ss.kind = 'normal';
$$;

-- Existing orders: the count is derived from what the parts already say, so a
-- row delivered before this migration reads the same as one after it.
update orders o
   set parts_delivered = order_parts_delivered(o.id)
 where o.parts_delivered is distinct from order_parts_delivered(o.id);

-- 0026's apply_order_event, unchanged except for the write it makes: the count
-- is written in the same statement as derived_status, so no status change can
-- move one without the other.
create or replace function apply_order_event() returns trigger
language plpgsql as $$
declare
  v_flow text;
  v_current text;
  v_step status_steps%rowtype;
begin
  if new.part_id is not null then
    select flow_code, status_code into v_flow, v_current
      from order_parts where id = new.part_id;
    if not found then
      raise exception 'apply_order_event: unknown part %', new.part_id;
    end if;
    select * into v_step from status_steps
     where flow_code = v_flow and code = new.status_code;
    if not found then
      raise exception 'apply_order_event: status % is not in flow %',
        new.status_code, v_flow;
    end if;
    if new.actor_role is null
       or not (new.actor_role = any(v_step.set_by_roles)) then
      raise exception 'apply_order_event: role % cannot set status %',
        new.actor_role, new.status_code;
    end if;
    if exists (select 1 from status_steps ss
               where ss.flow_code = v_flow and ss.code = v_current
                 and ss.is_terminal) then
      raise exception 'apply_order_event: part % is already in terminal status %',
        new.part_id, v_current;
    end if;
    update order_parts
       set status_code = new.status_code,
           accepted_at = case when new.status_code = 'accepted' then new.at else accepted_at end,
           ready_at = case when new.status_code in ('ready', 'ready_for_pickup') then new.at else ready_at end
     where id = new.part_id;
  end if;
  update orders
     set derived_status = derive_order_status(new.order_id),
         parts_delivered = order_parts_delivered(new.order_id)
   where id = new.order_id;
  return new;
end;
$$;

-- The customer's notification row. A change of derived_status speaks exactly as
-- it did in 0047; a rise in parts_delivered with no change of derived_status is
-- a bag that arrived while the order is still running, and it says so. A write
-- that does both (the last bag, or a single-bag order) is announced once, by
-- the status push.
create or replace function enqueue_order_status_notification()
returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_notifies boolean;
  v_key text;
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

    insert into notifications (user_id, order_id, type, status_code, text_key)
    values (new.customer_id, new.id, 'order_status', new.derived_status,
            coalesce(v_key, 'status.' || new.derived_status));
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

drop trigger if exists orders_status_notification on orders;
create trigger orders_status_notification
  after update of derived_status, parts_delivered on orders
  for each row
  when ((new.derived_status is not null
         and old.derived_status is distinct from new.derived_status)
        or (new.parts_delivered > coalesce(old.parts_delivered, 0)))
  execute function enqueue_order_status_notification();
