-- 0199: an admin cancellation reaches the audit trail.
--
-- admin_cancel_order (0053) cancelled the open parts, cancelled their items and
-- cancelled the order row, and wrote no audit_log row - while every other admin
-- action does: assign rider (0053:241), record refusal (0065:83), promos (0067),
-- settle and payout (0145). The audit page offers "Cancelled an order" in its
-- What filter and carries the label in both languages
-- (web/src/features/admin-audit/domain/audit.ts), so the screen advertised an
-- action no code path ever wrote. An admin could stop an order and the trail an
-- admin uses to answer "who cancelled this, and why" would not show it.
--
-- The row carries what the admin typed and how much it stopped, in the shape
-- admin_assign_rider already uses: the reason and the number of open parts the
-- cancel closed. A refused cancel (already final, unknown order, reason too
-- long) writes nothing, because it returns before the insert.

create or replace function admin_cancel_order(p_order_id uuid, p_reason text default null)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_orders_guard();
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
  v_part record;
  v_count int := 0;
begin
  if length(v_reason) > 200 then
    raise exception using errcode = 'P0001', message = 'admin_orders:reason_too_long';
  end if;
  perform 1 from orders where id = p_order_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'admin_orders:order_not_found';
  end if;
  for v_part in
    select p.id from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where p.order_id = p_order_id and not ss.is_terminal
     order by p.created_at, p.id
  loop
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role, meta)
    values (p_order_id, v_part.id, 'cancelled', v_uid, 'admin',
            jsonb_build_object('source', 'admin_cancel_order', 'reason', v_reason));
    update order_items set cancelled_at = now()
     where part_id = v_part.id and cancelled_at is null;
    v_count := v_count + 1;
  end loop;
  if v_count = 0 then
    raise exception using errcode = 'P0001', message = 'admin_orders:already_final';
  end if;
  update orders set cancelled_at = now(), cancel_reason = v_reason where id = p_order_id;
  -- the cancellation is the admin's decision, and the trail is the only place
  -- that says so: the order row records the reason but not the person
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_cancel_order', 'orders', p_order_id::text,
          jsonb_build_object('reason', v_reason, 'parts', v_count));
  return admin_order_json(p_order_id);
end;
$$;

comment on function admin_cancel_order(uuid, text) is
  'Cancel a whole order from the admin: one cancelled event per open part, the reason on the order, and an audit_log row naming the admin (0199).';
