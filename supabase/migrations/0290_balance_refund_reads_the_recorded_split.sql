-- 0290: the balance refunds the share it recorded when it took the money.
--
-- QA, 22 Dec 2026, found in the fix for the over-refund. 0286's refund read the
-- part's price as it stood when the part died, so a part re-priced or repaired
-- after payment changed what the customer got back: paid 1000, the part cut to
-- 600, the part rejected, and he got 600 for food that never arrived. The cap
-- only ever held the refund down, never up, so the customer was short-changed
-- and the balance statement did not say why.
--
-- The split is now written down at the moment the money leaves, on the payment
-- row itself: each part's share, plus a 'fee' share for the part of the total
-- that is not in any part (the delivery fee, less any discount). The shares sum
-- to exactly what the balance took, so the caps and the keys in 0286 still
-- agree, and the refund reads the recorded share instead of today's prices.
--
-- An order paid before this migration has no recorded split. Those rows fall
-- back to today's arithmetic - the part's items less its discounts - which is
-- what 0286 did, so nothing that already happened changes and nothing pays
-- nothing. The refund says which case it is in the entry's note.

-- Which record is authoritative, for whoever reconciles: on a refusal 0272 writes
-- a negative refusal_food_due to the customer's ledger for the same share this
-- credits to his balance. They are not two payments. The balance credit is what
-- actually returns to him and what he can spend or withdraw; the ledger row is
-- the books' record of food he did not pay for. Nothing pays both, and a
-- reconciliation should read the balance entry as the money and the ledger row
-- as the accounting.
alter table customer_balance_entries
  add column if not exists split jsonb;

-- 0286 named this trigger order_events_refund_the_balance, which only runs after
-- order_events_apply because 'refund' sorts after 'apply'. That is a silent
-- dependency: the "no live part" test reads order_parts.status_code, which the
-- apply trigger writes, so a trigger named to sort between them would make the
-- fee quietly never come back. The zz prefix makes the order the name's job
-- rather than the alphabet's, and it is the only name this file changes.
drop trigger if exists order_events_refund_the_balance on order_events;
drop trigger if exists order_events_zz_refund_the_balance on order_events;
create trigger order_events_zz_refund_the_balance
  after insert on order_events
  for each row execute function balance_order_refund_on_event();

comment on column customer_balance_entries.split is
  'For an order_payment row: the per-part shares recorded when the money left, keyed by part id, plus "fee". Sums to amount_piasters. Null on rows written before 0290, which the refund reads with today''s arithmetic.';

-- Pay one order from the balance, recording the split at the same moment.
-- Everything else is 0286's function, including the state guard.
create or replace function pay_order_from_balance(p_order_id uuid)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_order orders%rowtype;
  v_balance bigint;
  v_parts bigint;
  v_split jsonb;
begin
  select * into v_order from orders where id = p_order_id for update;
  if not found then
    raise exception 'order not found' using errcode = 'P0002';
  end if;
  if not is_admin() and (v_uid is null or v_order.customer_id <> v_uid) then
    raise exception 'not your order' using errcode = '42501';
  end if;
  if v_order.cancelled_at is not null then
    raise exception 'this order is cancelled' using errcode = '22023';
  end if;
  if wallet_order_settled(v_order.id) then
    raise exception 'this order has already been settled' using errcode = '22023';
  end if;
  if exists (select 1 from wallet_payment_claims c
              where c.order_id = v_order.id and c.status = 'declared') then
    raise exception 'this order is waiting for a wallet payment' using errcode = '22023';
  end if;
  -- the vendor has accepted, or the rider has it: the method is no longer the
  -- customer's to change, which is the window cancel_order (0036) respects
  if exists (select 1
               from order_parts p
               join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
              where p.order_id = v_order.id
                and p.status_code not in ('placed', 'accepted')
                and not (ss.is_terminal and ss.kind <> 'normal')) then
    raise exception 'this order has already started: it can no longer be paid from the balance'
      using errcode = '22023';
  end if;
  if v_order.payment_method = 'balance' then
    return jsonb_build_object('ok', true, 'already', true, 'orderId', v_order.id,
                              'balancePiasters', customer_balance_piasters(v_order.customer_id));
  end if;
  if v_order.payment_method is distinct from 'cash'
     and not method_collects_at_door(v_order.payment_method) then
    raise exception 'this order is already paid by %', v_order.payment_method
      using errcode = '22023';
  end if;

  v_balance := customer_balance_piasters(v_order.customer_id);
  if v_balance < v_order.total_payable then
    raise exception 'the balance does not cover this order' using errcode = '22023';
  end if;

  -- what each part is worth at the moment the customer pays, and the rest of the
  -- total as one 'fee' share, so the split adds up to exactly what leaves
  select coalesce(sum(p.items_total - coalesce(p.vendor_discount, 0)
                      - coalesce(p.promo_discount, 0)), 0)
    into v_parts
    from order_parts p where p.order_id = v_order.id;
  select coalesce(jsonb_object_agg(p.id::text,
                    p.items_total - coalesce(p.vendor_discount, 0)
                      - coalesce(p.promo_discount, 0)), '{}'::jsonb)
    into v_split
    from order_parts p where p.order_id = v_order.id;
  v_split := v_split || jsonb_build_object('fee', v_order.total_payable - v_parts);

  insert into customer_balance_entries
    (user_id, amount_piasters, reason, source_kind, source_id, order_id, note, split)
  values (v_order.customer_id, -v_order.total_payable, 'order_payment',
          'order', v_order.id, v_order.id,
          coalesce(order_code(v_order.id), ''), v_split);

  update orders set payment_method = 'balance' where id = v_order.id;

  return jsonb_build_object('ok', true, 'orderId', v_order.id,
                            'paidPiasters', v_order.total_payable,
                            'balancePiasters', customer_balance_piasters(v_order.customer_id));
end $$;

revoke execute on function pay_order_from_balance(uuid) from public, anon;
grant execute on function pay_order_from_balance(uuid) to authenticated;

-- The refund, reading the recorded split. Everything 0286 does about caps, keys
-- and "once per cause" is unchanged; only where a share comes from is new.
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

    if v_credit > 0 then
      perform customer_balance_credit(v_order.customer_id, v_credit, 'refund_order',
                                      'order', v_key, p_order_id,
                                      'order ' || coalesce(order_code(p_order_id), '')
                                      || case when v_recorded then ' returned' else ' returned (no recorded split)' end);
    end if;

    -- the fee share comes back too, once, when this event left no live part on
    -- the order: a one-part order rejected outright never sets cancelled_at
    -- (0099), so the cancellation path never runs and the fee would be stranded
    -- with Ali for a delivery that never happened. Keyed by the order, so a
    -- cancellation afterwards finds it already paid and adds nothing.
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
      select coalesce(sum(e.amount_piasters), 0) into v_credited
        from customer_balance_entries e
       where e.order_id = p_order_id and e.reason = 'refund_order';
      v_credit := least(greatest(v_share, 0), v_paid - v_credited);
      if v_credit > 0 then
        perform customer_balance_credit(v_order.customer_id, v_credit, 'refund_order',
                                        'order', p_order_id, p_order_id,
                                        'delivery fee returned for order '
                                        || coalesce(order_code(p_order_id), ''));
      end if;
    end if;
    return true;
  else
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
      select coalesce(sum(e.amount_piasters), 0) into v_credited
        from customer_balance_entries e
       where e.order_id = p_order_id and e.reason = 'refund_order';
      v_credit := least(greatest(v_share, 0), v_paid - v_credited);
      if v_credit > 0 then
        perform customer_balance_credit(v_order.customer_id, v_credit, 'refund_order',
                                        'order', v_part.id, p_order_id,
                                        'order ' || coalesce(order_code(p_order_id), '')
                                        || case when v_recorded then ' returned' else ' returned (no recorded split)' end);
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
    select coalesce(sum(e.amount_piasters), 0) into v_credited
      from customer_balance_entries e
     where e.order_id = p_order_id and e.reason = 'refund_order';
    v_credit := least(greatest(v_share, 0), v_paid - v_credited);
    if v_credit > 0 then
      perform customer_balance_credit(v_order.customer_id, v_credit, 'refund_order',
                                      'order', p_order_id, p_order_id,
                                      'delivery fee returned for order '
                                      || coalesce(order_code(p_order_id), ''));
    end if;
    return true;
  end if;
end $$;

revoke execute on function balance_order_refunds_itself(uuid, uuid) from public, anon, authenticated;
grant execute on function balance_order_refunds_itself(uuid, uuid) to service_role;
