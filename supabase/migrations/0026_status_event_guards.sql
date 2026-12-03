-- 0026: mixed-terminal derived status (review item 6) and order event
-- validation (review item 11).

create or replace function derive_order_status(p_order_id uuid) returns text
language plpgsql stable as $$
declare
  v_total int;
  v_delivered int;
  v_cancelled int;
  v_earliest text;
begin
  select count(*),
         count(*) filter (where ss.is_terminal and ss.kind = 'normal'),
         count(*) filter (where ss.is_terminal and ss.kind in ('cancel', 'reject'))
    into v_total, v_delivered, v_cancelled
    from order_parts p
    join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
   where p.order_id = p_order_id;

  if v_total is null or v_total = 0 then
    return null;
  end if;
  if v_delivered = v_total then
    return 'delivered';
  end if;
  if v_cancelled = v_total then
    return 'cancelled';
  end if;
  -- all-terminal mixed outcome: delivered if at least one part delivered,
  -- else cancelled [SPEC PICK, delegated by Ali, review item 6]
  if v_delivered + v_cancelled = v_total then
    return case when v_delivered > 0 then 'delivered' else 'cancelled' end;
  end if;

  -- otherwise the earliest step among the active parts
  select ss.code into v_earliest
    from order_parts p
    join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
   where p.order_id = p_order_id and not ss.is_terminal
   order by ss.position limit 1;
  return coalesce(v_earliest, 'placed');
end;
$$;

-- validate every event: the step must belong to the part's flow, the
-- actor's role must be allowed to set it, and terminal parts cannot move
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
  update orders set derived_status = derive_order_status(new.order_id)
   where id = new.order_id;
  return new;
end;
$$;
