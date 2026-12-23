-- 0303: the customer's call and the flag, from the same correction.
--
-- 0264's submit answered 'used' for a refunded transfer, which reads as though the
-- money vanished, and 0262 cleared the refund flag on a match. Both bodies were
-- edited in place first; they are new migrations now, and those files are back to
-- what landed. submit says 'refunded' when the balance holds a row for the
-- message, falls back to 'used' for a message merely stamped as returned, and
-- every other answer it gives is unchanged.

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
create or replace function wallet_message_refund_cleared_by_match() returns trigger
language plpgsql as $$
begin
  -- a refunded message keeps its flag: the money is back in the customer's
  -- balance (0282). The match paths refuse such a message outright.
  if new.status = 'matched' and new.refunded_at is null then
    new.refund_owed_at := null;
  end if;
  return new;
end $$;

revoke execute on function submit_wallet_payment(uuid, text, bigint) from public, anon;
grant execute on function submit_wallet_payment(uuid, text, bigint) to authenticated;
