-- 0264: the two calls that promise a payment answer for the order they are on.
--
-- QA, 21 Dec 2026, items 5, 6 and 8. The claim guard (0260) refuses an order that
-- cannot take a wallet payment, but a guard is the last line, not the answer the
-- screen needs: a customer looking at a delivered order, or at an order whose
-- wait has run out while it is still live on the vendor board, has to be told
-- what is actually true. And the switch Ali keeps off until the flow is proven
-- end to end stopped the text message but not the payment.
--
-- Nothing here changes the shape of the flow: same claim, same deadline, same
-- one code. Only the answers and the two refusals are new.

-- The customer's one call, from 0242, with four changes:
--   * the switch is checked here, so it stops the payment and not only the SMS
--   * an order whose money is already settled answers 'closed'
--   * a wait that ran out answers 'waiting' with held, not 'expired', while the
--     order is still live: 0243 only schedules its sweep when pg_cron exists, and
--     telling the customer the order was cancelled sends them to place a second
--   * a transfer with nothing to pay for is recorded as a refund owed (0262)
--
--   paid      the code is this order's payment; nothing left to do
--   waiting   no message with that code has arrived yet; ask again shortly.
--             held: true means the wait ran out and a person has to look at it
--   used      that code already paid another order, or was dismissed
--   mismatch  the code is ours but the amount is not this order's total
--   queued    a message arrived and a person has to look at it (0238's locks)
--   closed    this order's money is already settled: delivered, or its cash is in
--             the ledger. Paying it now would be a refund, not a payment
--   expired   the order is cancelled, so there is nothing left to pay
create or replace function submit_wallet_payment(p_order_id uuid, p_code text, p_price bigint)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_order orders%rowtype;
  v_claim wallet_payment_claims%rowtype;
  v_code text := wallet_digits(p_code);
  v_msg inbound_wallet_messages%rowtype;
  v_wait numeric := coalesce(setting_num('wallet_payment_wait_min'), 15);
  v_result jsonb;
begin
  select * into v_order from orders where id = p_order_id;
  if not found then
    raise exception 'order not found' using errcode = 'P0002';
  end if;
  if not is_admin() and (v_uid is null or v_order.customer_id <> v_uid) then
    raise exception 'not your order' using errcode = '42501';
  end if;
  -- the switch is Ali's, and it gates the payment as well as the text message
  if not coalesce(setting_bool('wallet_customer_payments_enabled'), false) then
    raise exception 'wallet payments are switched off' using errcode = '22023';
  end if;
  if v_code is null or v_code !~ '^[0-9]{6,20}$' then
    raise exception 'that is not a transaction code' using errcode = '22023';
  end if;
  if v_order.cancelled_at is not null then
    return jsonb_build_object('status', 'expired', 'orderId', v_order.id);
  end if;
  -- delivered, or its cash already in the ledger: this money would be a refund
  if wallet_order_settled(v_order.id) then
    return jsonb_build_object('status', 'closed', 'orderId', v_order.id);
  end if;
  -- the price is checked, not trusted: the order's own total is the number
  if p_price is distinct from v_order.total_payable then
    return jsonb_build_object('status', 'mismatch', 'orderId', v_order.id,
                              'expectedPiasters', v_order.total_payable);
  end if;

  select * into v_claim from wallet_payment_claims where order_id = p_order_id for update;
  if found and v_claim.status = 'confirmed' then
    return jsonb_build_object('status', 'paid', 'orderId', v_order.id, 'kind', v_claim.match_kind);
  end if;
  -- the wait ran out but nobody has cancelled the order: the money may still
  -- arrive and a person may still settle it, so the customer waits rather than
  -- being sent to order again
  if found and (v_claim.status = 'expired'
                or (v_claim.expires_at is not null and v_claim.expires_at <= now())) then
    return jsonb_build_object('status', 'waiting', 'orderId', v_order.id,
                              'held', true, 'expiresAt', v_claim.expires_at);
  end if;

  -- the deadline is set once and never extended by a re-check
  insert into wallet_payment_claims as c
    (order_id, declared_reference, amount_piasters, status, expires_at)
  values (p_order_id, v_code, v_order.total_payable, 'declared',
          now() + make_interval(mins => v_wait::int))
  on conflict (order_id) do update
    set declared_reference = excluded.declared_reference,
        amount_piasters = excluded.amount_piasters,
        expires_at = coalesce(c.expires_at, excluded.expires_at)
  returning * into v_claim;

  select * into v_msg from inbound_wallet_messages m
   where m.parsed_reference = v_code and m.kind = 'incoming'
   order by coalesce(m.message_at, m.received_at, m.created_at) desc
   limit 1;

  if not found then
    -- the screen shows the USSD string to dial, so the server composes it: the
    -- number and the template are settings Ali edits, and the price is the
    -- order's own total. The app never builds the string itself.
    return jsonb_build_object('status', 'waiting', 'orderId', v_order.id,
                              'expiresAt', v_claim.expires_at,
                              'ussd', wallet_ussd_string(v_order.total_payable));
  end if;
  if v_msg.status <> 'unmatched' then
    return jsonb_build_object('status', 'used', 'orderId', v_order.id);
  end if;
  -- the money for this transfer is in the customer's balance: say so, because
  -- "used" reads as though the money vanished. The test is the balance entry and
  -- not a flag, so it answers the same whether the credit came from 0282 or from
  -- a return after a withdrawal, and a refunded transfer can never be
  -- un-refunded because nothing clears that row.
  if exists (select 1 from customer_balance_entries e
              where e.source_kind = 'message' and e.source_id = v_msg.id) then
    return jsonb_build_object('status', 'refunded', 'orderId', v_order.id, 'why', 'refunded');
  end if;
  -- a transfer stamped as returned but with no balance row of its own is the
  -- older shape of the same fact: it is still spent, and still not a payment
  if v_msg.refunded_at is not null then
    return jsonb_build_object('status', 'used', 'orderId', v_order.id, 'why', 'refunded');
  end if;
  -- the newest copy of the code being unmatched does not make a spent code
  -- payable: if this code already paid another order, the answer the contract
  -- promises is used, not a wait on a code that can never pay
  if exists (select 1 from inbound_wallet_messages o
              where o.parsed_reference = v_code and o.status = 'matched' and o.id <> v_msg.id) then
    return jsonb_build_object('status', 'used', 'orderId', v_order.id);
  end if;
  if v_msg.parsed_amount_piasters is distinct from v_order.total_payable then
    return jsonb_build_object('status', 'mismatch', 'orderId', v_order.id,
                              'expectedPiasters', v_order.total_payable);
  end if;

  v_result := match_wallet_message(v_msg.id);
  if v_result ->> 'result' = 'matched' then
    return jsonb_build_object('status', 'paid', 'orderId', v_order.id, 'kind', v_result ->> 'kind');
  end if;
  -- the same rule the webhook applies (0262): a transfer no live order can take
  -- is money we are holding and Ali owes back
  if v_result ->> 'why' = 'no_candidate' then
    perform wallet_message_refund_owed(v_msg.id);
  end if;
  -- the balance did not chain, or more than one order claims this code: a
  -- person decides, and the queue already has the message
  return jsonb_build_object('status', 'queued', 'orderId', v_order.id, 'why', v_result ->> 'why');
end $$;

revoke execute on function submit_wallet_payment(uuid, text, bigint) from public, anon;
grant execute on function submit_wallet_payment(uuid, text, bigint) to authenticated;

-- The admin's field, from 0239, with the same switch. An admin may still attach a
-- transfer that really arrived (0239's admin_attach_wallet_message), because that
-- is recording money rather than promising it, but nobody promises a new wallet
-- payment while the switch is off.
create or replace function declare_wallet_payment(
  p_order_id uuid,
  p_reference text default null,
  p_payer_wallet text default null)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_order orders%rowtype;
  v_uid uuid := (select auth.uid());
  v_reference text := wallet_digits(p_reference);
  v_wallet text := wallet_digits(p_payer_wallet);
  v_claim wallet_payment_claims%rowtype;
begin
  select * into v_order from orders where id = p_order_id;
  if not found then
    raise exception 'order not found' using errcode = 'P0002';
  end if;
  if not is_admin() and (v_uid is null or v_order.customer_id <> v_uid) then
    raise exception 'not your order' using errcode = '42501';
  end if;
  if not coalesce(setting_bool('wallet_customer_payments_enabled'), false) then
    raise exception 'wallet payments are switched off' using errcode = '22023';
  end if;
  if v_order.cancelled_at is not null then
    raise exception 'order is cancelled' using errcode = '22023';
  end if;
  if wallet_order_settled(v_order.id) then
    raise exception 'this order has already been settled' using errcode = '22023';
  end if;
  if coalesce(v_order.total_payable, 0) <= 0 then
    raise exception 'order has nothing to pay' using errcode = '22023';
  end if;
  if v_reference is null and v_wallet is null then
    raise exception 'say which transfer this is: a transaction number or the wallet paying'
      using errcode = '22023';
  end if;

  select * into v_claim from wallet_payment_claims where order_id = p_order_id for update;
  if found and v_claim.status = 'confirmed' then
    raise exception 'this order is already paid' using errcode = '22023';
  end if;

  insert into wallet_payment_claims as c
    (order_id, declared_reference, declared_payer_wallet, amount_piasters, expires_at)
  values (p_order_id, v_reference, v_wallet, v_order.total_payable,
          now() + make_interval(mins => coalesce(setting_num('wallet_payment_wait_min')::int, 15)))
  on conflict (order_id) do update
    set declared_reference = excluded.declared_reference,
        declared_payer_wallet = excluded.declared_payer_wallet,
        amount_piasters = excluded.amount_piasters,
        status = 'declared',
        -- a claim declared again gets a fresh deadline: the customer who could
        -- not find their transaction number and came back must not inherit the
        -- expired one, or the order sits price-locked until the sweep kills it.
        -- submit (0264) is the opposite case on purpose: a re-check there must
        -- never extend the wait it set the first time.
        expires_at = excluded.expires_at
  returning * into v_claim;

  return jsonb_build_object(
    'claim_id', v_claim.id,
    'order_id', v_claim.order_id,
    'reference', v_claim.declared_reference,
    'payer_wallet', v_claim.declared_payer_wallet,
    'amount_piasters', v_claim.amount_piasters,
    'status', v_claim.status);
end $$;

revoke execute on function declare_wallet_payment(uuid, text, text) from public, anon;
grant execute on function declare_wallet_payment(uuid, text, text) to authenticated;
