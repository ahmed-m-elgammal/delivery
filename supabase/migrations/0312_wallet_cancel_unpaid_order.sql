-- 0312: an order whose cash is already in the ledger is not cancelled.
--
-- 0280 landed, so its text stays as it landed; the definition below is the one
-- that file holds today and the one the branch means: the sweep that expires a
-- claim asks this function, and a part whose cash the rider already collected
-- is over and paid, not an unpaid order to cancel. Test 280 asserts both halves.

create or replace function wallet_cancel_unpaid_order(p_order_id uuid)
returns boolean
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_part record;
begin
  -- already cancelled by the customer or by an admin: nothing to close, and the
  -- caller counts it as not cancelled
  if not exists (select 1 from orders o where o.id = p_order_id and o.cancelled_at is null) then
    return false;
  end if;

  -- delivered, or its cash already in the ledger: the order is over and paid,
  -- and cancelling it now would put a settled order on the refund list and on
  -- every admin screen. The project has no pg_cron, so the first run after this
  -- ships meets a backlog of claims past their deadline: a settled one among
  -- them is left alone (the query in the pull request lists what it will close).
  if wallet_order_settled(p_order_id) then
    return false;
  end if;

  -- the same shape as a customer's own cancel (0036): one 'cancelled' event per
  -- part that is still moving, the lines marked cancelled, then the order
  for v_part in
    select p.id from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where p.order_id = p_order_id and not ss.is_terminal
     order by p.created_at, p.id
  loop
    insert into order_events (order_id, part_id, status_code, actor_role, meta)
    values (p_order_id, v_part.id, 'cancelled', 'system',
            jsonb_build_object('source', 'wallet_payment_timeout',
                               'reason', 'the payment did not arrive in time'));
    update order_items set cancelled_at = now()
     where part_id = v_part.id and cancelled_at is null;
  end loop;

  update orders
     set cancelled_at = now(), cancel_reason = 'wallet payment did not arrive in time'
   where id = p_order_id and cancelled_at is null;
  return true;
end $$;
