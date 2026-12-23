-- 0306: the refund reads the order's rows once, and finds them by an index.
--
-- 0301 reads the refund back from customer_balance_entries twice per dead part:
-- once for the paid total, then again inside the loop for "how much has been
-- refunded so far". Nothing indexed (order_id, reason), so each of those is a
-- sequential scan of every customer's rows, and an order with four dead parts
-- scanned the table four times inside one cancellation.
--
-- Two changes, no change in what is paid:
--   * the loop carries a running total, advanced only when a credit row is
--     actually written, so the sum is read once and never again;
--   * the index makes the one read that remains an index scan.
--
-- The event trigger also asks for the whole order rather than one part: every
-- part of an order shares the order, so one pass settles all the parts that are
-- dead. Each part is still credited under its own key, so a replay of the same
-- event credits nothing.
create index if not exists customer_balance_entries_order
  on customer_balance_entries (order_id, reason);

comment on index customer_balance_entries_order is
  'The refund path reads an order''s own rows by order and reason (0306). Without it both the paid total and the refunded total are a sequential scan of every customer''s balance.';

create or replace function balance_order_refunds_itself(
  p_order_id uuid,
  p_part_id uuid default null)
returns boolean
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_order orders%rowtype;
  v_paid bigint;
  v_credited bigint;
  v_remaining bigint;
  v_split jsonb;
  v_share bigint;
  v_credit bigint;
  v_key uuid;
  v_recorded boolean;
  v_part record;
begin
  select * into v_order from orders where id = p_order_id;
  if not found then
    return false;
  end if;

  -- the one read of the order's own rows: what he paid, and the split recorded
  -- with it. Both are indexed by (order_id, reason) since this migration.
  select coalesce(-sum(e.amount_piasters), 0),
         (array_agg(e.split order by e.created_at))[1]
    into v_paid, v_split
    from customer_balance_entries e
   where e.order_id = p_order_id and e.reason = 'order_payment';
  if v_paid <= 0 then
    return false;
  end if;
  v_recorded := v_split is not null;

  select coalesce(sum(e.amount_piasters), 0) into v_credited
    from customer_balance_entries e
   where e.order_id = p_order_id and e.reason = 'refund_order';
  v_remaining := v_paid - v_credited;
  if v_remaining <= 0 then
    return false;
  end if;

  if p_part_id is not null then
    -- the share recorded when the customer paid, so a re-price or a repair after
    -- payment cannot change what he gets back; an order paid before 0290 has no
    -- recorded split and falls back to today's arithmetic, which is what 0286 did
    v_share := case when v_recorded
                    then coalesce((v_split ->> p_part_id::text)::bigint, 0)
                    else (select p.items_total - coalesce(p.vendor_discount, 0)
                                 - coalesce(p.promo_discount, 0)
                            from order_parts p where p.id = p_part_id and p.order_id = p_order_id)
               end;
    v_credit := least(coalesce(v_share, 0), v_remaining);
    v_key := p_part_id;

    if v_credit > 0 and customer_balance_credit(v_order.customer_id, v_credit, 'refund_order',
                                                'order', v_key, p_order_id,
                                                'order ' || coalesce(order_code(p_order_id), '')
                                                || case when v_recorded then ' returned' else ' returned (no recorded split)' end) then
      -- only a row that was written moves the total: a replay answers false and
      -- the money it would have paid is already inside v_credited
      v_credited := v_credited + v_credit;
    end if;

    -- the fee comes back only when every part of the order is dead. A part that
    -- delivered means the trip happened and the fee stays with Ali; a part that is
    -- held, paused or simply still open is alive, so the fee waits for it.
    if not exists (select 1
                     from order_parts p
                     join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
                    where p.order_id = p_order_id
                      and not (p.status_code in ('rejected', 'refused', 'cancelled')
                               or (ss.is_terminal and ss.kind <> 'normal'))) then
      v_share := case when v_recorded then coalesce((v_split ->> 'fee')::bigint, 0)
                      else v_order.delivery_fee_total - coalesce(v_order.delivery_discount, 0) end;
      v_credit := least(greatest(v_share, 0), v_paid - v_credited);
      if v_credit > 0 and customer_balance_credit(v_order.customer_id, v_credit, 'refund_order',
                                                  'order', p_order_id, p_order_id,
                                                  'delivery fee returned for order '
                                                  || coalesce(order_code(p_order_id), '')) then
        v_credited := v_credited + v_credit;
      end if;
    end if;
    return true;
  end if;

  -- The whole order. One credit per cause, each under its own key: every dead
  -- part under its part id, then the fee once under the order id. A key
  -- therefore always means one cause with one amount, so a collision can only
  -- be the same cause twice - which is what stops a fee already credited at the
  -- last part's death from swallowing the cancellation's refund.
  for v_part in
    select p.id
      from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where p.order_id = p_order_id
       -- a dead part, or any part of a cancelled order that did NOT deliver: a
       -- delivered part keeps its money with the platform, because Ali still
       -- pays the vendor for food that arrived
       and (p.status_code in ('rejected', 'refused', 'cancelled')
            or (ss.is_terminal and ss.kind <> 'normal')
            or (v_order.cancelled_at is not null
                and not (ss.is_terminal and ss.kind = 'normal')))
     order by p.id
  loop
    v_share := case when v_recorded
                    then coalesce((v_split ->> v_part.id::text)::bigint, 0)
                    else (select p.items_total - coalesce(p.vendor_discount, 0)
                                 - coalesce(p.promo_discount, 0)
                            from order_parts p where p.id = v_part.id)
               end;
    -- the running total, not a second read of the table: every part of an order
    -- shares the order, so what is left is the paid total minus what this pass
    -- has already written
    v_credit := least(greatest(v_share, 0), v_paid - v_credited);
    if v_credit > 0 and customer_balance_credit(v_order.customer_id, v_credit, 'refund_order',
                                                'order', v_part.id, p_order_id,
                                                'order ' || coalesce(order_code(p_order_id), '')
                                                || case when v_recorded then ' returned' else ' returned (no recorded split)' end) then
      v_credited := v_credited + v_credit;
    end if;
  end loop;

  -- the fee, once, under the order's own key, and only when every part is dead:
  -- a delivered part means the trip happened, so the fee stays with Ali even
  -- though the order was cancelled
  v_share := case when exists (select 1
                                 from order_parts p
                                 join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
                                where p.order_id = p_order_id
                                  and not (p.status_code in ('rejected', 'refused', 'cancelled')
                                           or (ss.is_terminal and ss.kind <> 'normal')))
                  then 0
                  when v_recorded then coalesce((v_split ->> 'fee')::bigint, 0)
                  else v_order.delivery_fee_total - coalesce(v_order.delivery_discount, 0) end;
  v_credit := least(greatest(v_share, 0), v_paid - v_credited);
  if v_credit > 0 and customer_balance_credit(v_order.customer_id, v_credit, 'refund_order',
                                              'order', p_order_id, p_order_id,
                                              'delivery fee returned for order '
                                              || coalesce(order_code(p_order_id), '')) then
    v_credited := v_credited + v_credit;
  end if;
  return true;
end $$;

revoke execute on function balance_order_refunds_itself(uuid, uuid) from public, anon, authenticated;
grant execute on function balance_order_refunds_itself(uuid, uuid) to service_role;

-- A part that dies asks for the whole order once, not for itself: the parts of
-- one order share the order, so one pass reads the split once and credits every
-- part that is dead. Each part keeps its own key, so the replay of an event that
-- already paid is a no-op, exactly as before.
create or replace function balance_order_refund_on_event() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.status_code in ('rejected', 'cancelled', 'refused') then
    perform balance_order_refunds_itself(new.order_id, null);
  end if;
  return new;
end $$;

drop trigger if exists order_events_zz_refund_the_balance on order_events;
create trigger order_events_zz_refund_the_balance
  after insert on order_events
  for each row execute function balance_order_refund_on_event();
