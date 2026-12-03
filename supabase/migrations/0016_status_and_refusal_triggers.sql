-- 0016: derived order status from append-only events, refusal flagging
-- (schema-v1 sections 4 and 5; rules-v1 Q26)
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

  -- otherwise the earliest step among the active parts
  select ss.code into v_earliest
    from order_parts p
    join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
   where p.order_id = p_order_id and not ss.is_terminal
   order by ss.position limit 1;
  return coalesce(v_earliest, 'placed');
end;
$$;

create or replace function apply_order_event() returns trigger
language plpgsql as $$
declare
  v_flow text;
begin
  if new.part_id is not null then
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
create trigger order_events_apply
  after insert on order_events
  for each row execute function apply_order_event();

-- refusal counting inside the rolling window; flag at the configured count
create or replace function update_refusal_flag() returns trigger
language plpgsql as $$
declare
  v_window int := coalesce(setting_num('refusal_window_days'), 90);
  v_flag_at int := coalesce(setting_num('refusal_flag_count'), 2);
  v_count int;
begin
  select count(*) into v_count from refusals
   where customer_id = new.customer_id
     and at >= now() - make_interval(days => v_window);
  update users
     set refusal_count = v_count,
         is_flagged = v_count >= v_flag_at
   where id = new.customer_id;
  return new;
end;
$$;
create trigger refusals_flag
  after insert on refusals
  for each row execute function update_refusal_flag();
