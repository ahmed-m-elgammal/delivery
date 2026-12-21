-- 0239: the four calls the wallet work needs from the server - one for the
-- checkout field that does not exist yet, three for the admin screen.
--
-- declare_wallet_payment is the field Ali's checkout will show once he opens
-- wallet payments: the transaction number the customer reads out of their own
-- SMS, and optionally the wallet they are paying from for the fallback path. It
-- is built now so the plumbing is complete, and it is inert until a screen
-- calls it: nothing in the customer app calls this function, and no order gets
-- a payment method out of it. The caller must be the order's own customer or an
-- admin, which is the same rule the rest of the customer surface uses.
--
-- The three admin calls are the queue screen: list what did not match, attach a
-- message to an order by hand, dismiss one that is not ours. Attach and dismiss
-- are admin-only, like every other admin write in this schema (is_admin() is the
-- single gate; a role is a user_roles row, never an address).

-- digits only, so "0101 007 3990" and "01010073990" are one wallet, and a
-- reference typed with spaces is the same reference
create or replace function wallet_digits(p_text text)
returns text
language sql immutable as $$
  select nullif(regexp_replace(coalesce(p_text, ''), '[^0-9]', '', 'g'), '')
$$;

-- What the customer says they will pay with. One claim per order: a second call
-- replaces the first while it is still only a claim, and is refused once it has
-- been confirmed by a real message.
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
  if v_order.cancelled_at is not null then
    raise exception 'order is cancelled' using errcode = '22023';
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
        -- a claim made here has to expire like one made at checkout, or the
        -- order stays price-locked and its parts stay held forever
        expires_at = coalesce(c.expires_at, excluded.expires_at)
  returning * into v_claim;

  return jsonb_build_object(
    'claim_id', v_claim.id,
    'order_id', v_claim.order_id,
    'reference', v_claim.declared_reference,
    'payer_wallet', v_claim.declared_payer_wallet,
    'amount_piasters', v_claim.amount_piasters,
    'status', v_claim.status);
end $$;

-- The queue. Raw text first, because that is what the admin is judging, then
-- what the parser read, then why it is still here. The chain state is computed
-- here rather than stored: it is a fact about the messages around this one.
create or replace function admin_wallet_inbound(p_status text default 'unmatched', p_limit int default 100)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_status text := coalesce(nullif(p_status, ''), 'unmatched');
  v_limit int := least(greatest(coalesce(p_limit, 100), 1), 300);
  v_rows jsonb;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if v_status not in ('unmatched', 'matched', 'dismissed') then
    raise exception 'unknown status %', v_status using errcode = '22023';
  end if;

  select coalesce(jsonb_agg(row_json order by at desc), '[]'::jsonb) into v_rows
  from (
    select
      coalesce(m.message_at, m.received_at, m.created_at) as at,
      jsonb_build_object(
        'id', m.id,
        'deviceId', m.device_id,
        'messageId', m.message_id,
        'kind', m.kind,
        'senderId', m.sender_id,
        'rawText', m.raw_text,
        'receivedAt', m.received_at,
        'messageAt', m.message_at,
        'parseStatus', m.parse_status,
        'parseNotes', m.parse_notes,
        'amountPiasters', m.parsed_amount_piasters,
        'payerWallet', m.parsed_payer_wallet,
        'payerName', m.parsed_payer_name,
        'payeeWallet', m.payee_wallet,
        'balancePiasters', m.parsed_balance_piasters,
        'reference', m.parsed_reference,
        'chain', wallet_balance_chain(m.id),
        'status', m.status,
        'matchKind', m.match_kind,
        'matchedOrderId', m.matched_order_id,
        'matchedOrderCode', case when m.matched_order_id is null then null
                                 else order_code(m.matched_order_id) end,
        'matchedAt', m.matched_at,
        'dismissedReason', m.dismissed_reason,
        'createdAt', m.created_at) as row_json
    from inbound_wallet_messages m
    where m.status = v_status
    order by coalesce(m.message_at, m.received_at, m.created_at) desc
    limit v_limit
  ) rows;

  return jsonb_build_object('status', v_status, 'rows', v_rows);
end $$;

-- An admin says: this message is the payment for this order. The claim is made
-- or confirmed here, with match_kind 'manual' so the record says a person
-- decided and not the matcher.
create or replace function admin_attach_wallet_message(p_message_id uuid, p_order_id uuid)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  m inbound_wallet_messages%rowtype;
  v_order orders%rowtype;
  v_claim wallet_payment_claims%rowtype;
  v_admin uuid := (select auth.uid());
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  select * into m from inbound_wallet_messages where id = p_message_id for update;
  if not found then
    raise exception 'message not found' using errcode = 'P0002';
  end if;
  if m.status <> 'unmatched' then
    raise exception 'this message is already %', m.status using errcode = '22023';
  end if;
  -- the money was handed back to the customer's balance (0282, 0284). Attaching
  -- it now would pay an order with money he can already withdraw.
  if m.refunded_at is not null then
    raise exception 'this transfer was already paid back to the customer%s, so it cannot pay an order',
      ' on ' || to_char(m.refunded_at at time zone 'Africa/Cairo', 'YYYY-MM-DD HH24:MI')
      using errcode = '22023';
  end if;

  -- the code is the identity of the money: if another message already paid with
  -- this transaction number, this one cannot pay anything
  if m.parsed_reference is not null and exists (
       select 1 from inbound_wallet_messages o
        where o.parsed_reference = m.parsed_reference and o.status = 'matched' and o.id <> m.id) then
    raise exception 'this transaction number already paid an order' using errcode = '22023';
  end if;

  select * into v_order from orders where id = p_order_id for update;
  if not found then
    raise exception 'order not found' using errcode = 'P0002';
  end if;
  if v_order.cancelled_at is not null then
    raise exception 'this order was cancelled: this payment is a refund to arrange, not a payment for it'
      using errcode = '22023';
  end if;
  -- a person deciding is still deciding about money: the amount has to be the
  -- order's, or a 5 pound message could settle a 500 pound order
  if m.parsed_amount_piasters is not null
     and m.parsed_amount_piasters <> v_order.total_payable then
    raise exception 'this message is for % piasters and the order is %',
      m.parsed_amount_piasters, v_order.total_payable using errcode = '22023';
  end if;

  select * into v_claim from wallet_payment_claims where order_id = p_order_id for update;
  if found and v_claim.status = 'confirmed' then
    raise exception 'this order is already paid' using errcode = '22023';
  end if;

  if found then
    update wallet_payment_claims
       set status = 'confirmed', inbound_message_id = m.id, match_kind = 'manual', confirmed_at = now()
     where id = v_claim.id;
  else
    insert into wallet_payment_claims (order_id, amount_piasters, status, inbound_message_id, match_kind, confirmed_at)
    values (p_order_id, greatest(coalesce(v_order.total_payable, 0), 1), 'confirmed', m.id, 'manual', now());
  end if;

  update inbound_wallet_messages
     set status = 'matched', matched_order_id = p_order_id, matched_at = now(), match_kind = 'manual'
   where id = m.id;

  return jsonb_build_object('ok', true, 'order_id', p_order_id, 'order_code', order_code(p_order_id),
                            'message_id', m.id, 'by', v_admin);
end $$;

-- An admin says: this is not a payment for us. The row stays, with the reason
-- and who said so, because a dismissed message is evidence too.
create or replace function admin_dismiss_wallet_message(p_message_id uuid, p_reason text)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  m inbound_wallet_messages%rowtype;
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
  v_admin uuid := (select auth.uid());
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if v_reason is null then
    raise exception 'say why it is dismissed' using errcode = '22023';
  end if;

  select * into m from inbound_wallet_messages where id = p_message_id for update;
  if not found then
    raise exception 'message not found' using errcode = 'P0002';
  end if;
  if m.status = 'matched' then
    raise exception 'this message is the payment for an order' using errcode = '22023';
  end if;

  update inbound_wallet_messages
     set status = 'dismissed', dismissed_by = v_admin, dismissed_reason = v_reason
   where id = m.id;

  return jsonb_build_object('ok', true, 'message_id', m.id);
end $$;

revoke execute on function declare_wallet_payment(uuid, text, text) from public, anon;
revoke execute on function admin_wallet_inbound(text, int) from public, anon;
revoke execute on function admin_attach_wallet_message(uuid, uuid) from public, anon;
revoke execute on function admin_dismiss_wallet_message(uuid, text) from public, anon;
grant execute on function declare_wallet_payment(uuid, text, text) to authenticated;
grant execute on function admin_wallet_inbound(text, int) to authenticated;
grant execute on function admin_attach_wallet_message(uuid, uuid) to authenticated;
grant execute on function admin_dismiss_wallet_message(uuid, text) to authenticated;
