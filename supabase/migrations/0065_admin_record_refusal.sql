-- 0065: an admin records a customer refusal, and the money follows.
--
-- 0064 makes a refusals row write its ledger entries, but nothing in the app
-- records the refusal itself: no action inserts the row, so a customer who does
-- not take the order leaves no trace, no debt and no flag. This is that action.
--
-- Admin only (main, 4 Dec): the admin is on the live board when a rider reports
-- the refusal, and the same person decides the flag and the debt. The rider has
-- no screen yet, so rider access would need its own RLS path for a part the
-- rider holds; it is left for when that screen exists.
--
-- One call, one transaction:
--   1. the refusals row. 0064 writes the ledger from it: the fee, the
--      non-returnable food, the vendor's payout and the rider's earning
--   2. the part moves to cancelled through an order_events row, so the board,
--      the append-only history and the customer push all see it
--   3. the items are marked cancelled AFTER the ledger, because the food the
--      customer owes is counted from the items still standing
--   4. an audit_log row, because this charges a customer money
--
-- One refusal per part: a second call raises rather than inflating the rolling
-- count that flags a customer (rules-v1 section 7).
--
-- Errors are P0001 with message admin_orders:refusal_<code>, like the rest of
-- the admin order actions (0053), so the screen localizes by code.

create or replace function admin_record_refusal(p_part_id uuid, p_reason text default null)
returns uuid
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_orders_guard();
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
  v_part order_parts%rowtype;
  v_customer uuid;
  v_closed boolean;
  v_id uuid;
begin
  if length(v_reason) > 200 then
    raise exception using errcode = 'P0001', message = 'admin_orders:refusal_reason_too_long';
  end if;

  select * into v_part from order_parts where id = p_part_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'admin_orders:refusal_part_not_found';
  end if;

  -- the refusal check comes first: a second call on a part this function
  -- already cancelled should say so, not that the part is closed
  if exists (select 1 from refusals where part_id = p_part_id) then
    raise exception using errcode = 'P0001', message = 'admin_orders:refusal_already_recorded';
  end if;

  -- a part that already ended cannot be refused: delivered, collected,
  -- cancelled or rejected all mean the order is closed for that part
  select exists (
    select 1 from status_steps ss
     where ss.flow_code = v_part.flow_code and ss.code = v_part.status_code
       and ss.is_terminal)
    into v_closed;
  if v_closed then
    raise exception using errcode = 'P0001', message = 'admin_orders:refusal_part_closed';
  end if;

  select customer_id into v_customer from orders where id = v_part.order_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'admin_orders:refusal_part_not_found';
  end if;

  -- the refusal row first: 0064 turns it into the customer's debt
  insert into refusals (part_id, customer_id, reason)
  values (p_part_id, v_customer, v_reason)
  returning id into v_id;

  -- then the status, so the board and the customer see the part end
  insert into order_events (order_id, part_id, status_code, actor_id, actor_role, meta)
  values (v_part.order_id, p_part_id, 'cancelled', v_uid, 'admin',
          jsonb_build_object('source', 'admin_record_refusal', 'reason', v_reason));

  -- and only now the items, so the food the customer owes was counted above
  update order_items set cancelled_at = now()
   where part_id = p_part_id and cancelled_at is null;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_record_refusal', 'refusals', v_id::text,
          jsonb_build_object('part_id', p_part_id, 'order_id', v_part.order_id,
                             'reason', v_reason));

  return v_id;
end;
$$;

revoke execute on function admin_record_refusal(uuid, text) from public, anon;
grant execute on function admin_record_refusal(uuid, text) to authenticated;
