-- 0286: the balance is a way to pay, and a cancelled balance order pays back.
--
-- The balance is one more payment method, not a second checkout. 0248 made a
-- method a row with a flag rather than a name the code tests for, so adding it
-- is a row here plus the two functions that move the money. Because its flag is
-- collects_at_door = false, the rider's card, the rider's cash position and the
-- ledger's cash entry all follow without another edit: he collects nothing.
--
-- No ledger entry is written for the payment. The money was already the
-- platform's: it is a liability (a balance) moving into an order, not cash
-- arriving, and the ledger's cash_collected entry is about what a rider takes
-- at a door. Writing one here would put money in a rider's hands he never held.
--
-- Why place_order_from_balance and not a payment method on place_order: the
-- order and its payment have to be one transaction. Placed first and paid
-- second, a customer whose balance moved under him would be left with a cash
-- order he never chose, and someone would have to cancel it by hand. One call,
-- one transaction, and a refusal leaves no order at all.

insert into payment_methods (code, label, collects_at_door, active, sort) values
  ('balance', '{"ar": "رصيد ماركتك", "en": "Marketak balance"}', false, true, 25)
on conflict (code) do nothing;

comment on column payment_methods.label is
  'What the customer sees, in both languages. The app owns the final wording; this is the fallback an admin screen or a receipt uses.';

-- What the checkout asks before it offers the method: does this customer hold
-- enough for this order? Answers his own balance and nothing else.
create or replace function balance_checkout_status(p_amount bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_balance bigint;
begin
  if v_uid is null then
    raise exception 'sign in to choose a payment method' using errcode = '42501';
  end if;
  v_balance := customer_balance_piasters(v_uid);
  return jsonb_build_object(
    'balancePiasters', v_balance,
    -- no amount asked: is there anything at all to spend
    'coversAmount', case when p_amount is null then v_balance > 0
                         else v_balance >= p_amount end,
    'offersBalance', case when p_amount is null then v_balance > 0
                          else v_balance >= p_amount end);
end $$;

revoke execute on function balance_checkout_status(bigint) from public, anon;
grant execute on function balance_checkout_status(bigint) to authenticated;

-- Pay one order from the balance. The guards are the same questions the wallet
-- path asks, answered against a method whose money is already here: is it your
-- order, is it still open, is it already paid, and is there enough.
create or replace function pay_order_from_balance(p_order_id uuid)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_order orders%rowtype;
  v_balance bigint;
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
  if v_order.payment_method = 'balance' then
    -- the same call twice is the same payment, not a second one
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

  insert into customer_balance_entries
    (user_id, amount_piasters, reason, source_kind, source_id, order_id, note)
  values (v_order.customer_id, -v_order.total_payable, 'order_payment',
          'order', v_order.id, v_order.id,
          coalesce(order_code(v_order.id), ''));

  -- the order is a balance order from this moment: the rider is told to
  -- collect nothing, and the wallet path refuses to claim it (0260)
  update orders set payment_method = 'balance' where id = v_order.id;

  return jsonb_build_object('ok', true, 'orderId', v_order.id,
                            'paidPiasters', v_order.total_payable,
                            'balancePiasters', customer_balance_piasters(v_order.customer_id));
end $$;

revoke execute on function pay_order_from_balance(uuid) from public, anon;
grant execute on function pay_order_from_balance(uuid) to authenticated;

-- Place an order and pay it from the balance in one transaction. Same shape as
-- place_order (0035), which does every price and every guard; this adds the one
-- thing place_order cannot know, and rolls the whole order back if the money
-- is not there.
create or replace function place_order_from_balance(
  p_address_id uuid,
  p_lines jsonb,
  p_promo_code text default null,
  p_fulfilment text default 'delivery',
  p_idempotency_key text default null)
returns uuid
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_order uuid;
begin
  -- place_order is the only writer of an order, and it keeps every guard and
  -- every price. The fulfilment and the idempotency key go through it rather
  -- than being dropped here: a pickup order paid from the balance is the same
  -- order as any other, and a retried checkout must not place two.
  v_order := place_order(p_address_id, p_lines, p_promo_code, p_fulfilment, p_idempotency_key);
  perform pay_order_from_balance(v_order);
  return v_order;
end $$;

revoke execute on function place_order_from_balance(uuid, jsonb, text, text, text) from public, anon;
grant execute on function place_order_from_balance(uuid, jsonb, text, text, text) to authenticated;

-- An order paid from the balance and then cancelled or refused pays the money
-- straight back into the balance. This is Ali's case: refused at the door, or
-- cancelled for any reason, the customer's money returns to where he can see
-- it, without Ali sending anything by hand.
create or replace function balance_order_refunds_itself(p_order_id uuid)
returns boolean
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_order orders%rowtype;
  v_paid bigint;
begin
  select * into v_order from orders where id = p_order_id;
  if not found then
    return false;
  end if;

  -- what this order actually took from the balance, not what the order says
  -- now: a promo or a repair after payment must not change the refund
  select coalesce(-sum(e.amount_piasters), 0) into v_paid
    from customer_balance_entries e
   where e.order_id = p_order_id and e.reason = 'order_payment';
  if v_paid <= 0 then
    return false;
  end if;

  return customer_balance_credit(v_order.customer_id, v_paid, 'refund_order',
                                 'order', p_order_id, p_order_id,
                                 'order ' || coalesce(order_code(p_order_id), '') || ' returned');
end $$;

revoke execute on function balance_order_refunds_itself(uuid) from public, anon, authenticated;
grant execute on function balance_order_refunds_itself(uuid) to service_role;

-- a refused part: the vendor said no after the money was taken
create or replace function balance_order_refund_on_event() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.status_code in ('rejected', 'cancelled', 'refused') then
    perform balance_order_refunds_itself(new.order_id);
  end if;
  return new;
end $$;

create trigger order_events_refund_the_balance
  after insert on order_events
  for each row execute function balance_order_refund_on_event();

-- and a cancelled order: cancel_order (0036) and the sweeps set this column
create or replace function balance_order_refund_on_cancel() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.cancelled_at is not null and old.cancelled_at is null then
    perform balance_order_refunds_itself(new.id);
  end if;
  return new;
end $$;

create trigger orders_refund_the_balance
  after update of cancelled_at on orders
  for each row execute function balance_order_refund_on_cancel();
