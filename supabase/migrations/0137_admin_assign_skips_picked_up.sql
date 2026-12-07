-- admin_assign_rider no longer moves a bag the rider has already picked up.
-- Before: an admin on a stale board could assign rider B to a bag rider A had
-- just picked up (status picked_up or on_the_way). The bag stayed with A but
-- the cash_collected ledger row at delivery follows order_parts.rider_id, so
-- the cash landed on B. Now those bags are skipped; when no bag is left to
-- move the call raises admin_orders:already_picked_up. Everything else (who
-- can be picked, the offer rows, the audit row, the answer) is as in 0053.
-- Lock order unchanged: the orders row first, then the parts.

create or replace function admin_assign_rider(p_order_id uuid, p_rider_id uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_orders_guard();
  v_part record;
  v_count int := 0;
begin
  perform 1 from orders where id = p_order_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'admin_orders:order_not_found';
  end if;
  if not exists (
    select 1 from riders r
     where r.user_id = p_rider_id and r.vendor_id is null and r.is_online
       and exists (select 1 from user_roles ur
                    where ur.user_id = r.user_id and ur.role = 'rider' and ur.status = 'approved')) then
    raise exception using errcode = 'P0001', message = 'admin_orders:rider_unavailable';
  end if;
  for v_part in
    select p.id from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where p.order_id = p_order_id and p.fulfilment = 'delivery'
       and p.delivery_mode = 'platform_riders' and not ss.is_terminal
       and p.status_code not in ('picked_up', 'on_the_way')
     order by p.created_at, p.id
  loop
    update order_parts set rider_id = p_rider_id where id = v_part.id;
    -- one accepted offer per part: moving the order to another rider updates
    -- it in place instead of stacking a second one (the audit_log keeps who
    -- held it before)
    update dispatch_offers
       set rider_id = p_rider_id, offered_at = now(), answered_at = now()
     where part_id = v_part.id and answer = 'accepted';
    if not found then
      insert into dispatch_offers (part_id, rider_id, answer, answered_at)
      values (v_part.id, p_rider_id, 'accepted', now());
    end if;
    v_count := v_count + 1;
  end loop;
  if v_count = 0 then
    -- every open bag is already with its rider: say so, do not call it unassignable
    if exists (select 1 from order_parts p
                where p.order_id = p_order_id and p.fulfilment = 'delivery'
                  and p.delivery_mode = 'platform_riders'
                  and p.status_code in ('picked_up', 'on_the_way')) then
      raise exception using errcode = 'P0001', message = 'admin_orders:already_picked_up';
    end if;
    raise exception using errcode = 'P0001', message = 'admin_orders:not_assignable';
  end if;
  -- the parts changed, not the order row: touch it so Realtime tells every board
  update orders set updated_at = now() where id = p_order_id;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_assign_rider', 'orders', p_order_id::text,
          jsonb_build_object('rider_id', p_rider_id, 'parts', v_count));
  return admin_order_json(p_order_id);
end;
$$;
