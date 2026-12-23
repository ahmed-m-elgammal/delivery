-- 0309: the admin's attach, the restore and the refunds, as the branch means them.
--
-- 0262 and 0281 landed; these are the definitions those files hold today, moved
-- into a number the ledger has not seen.

create or replace function admin_attach_wallet_message(
  p_message_id uuid, p_order_id uuid, p_amount bigint default null)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  m inbound_wallet_messages%rowtype;
  v_order orders%rowtype;
  v_claim wallet_payment_claims%rowtype;
  v_admin uuid := (select auth.uid());
  v_amount bigint;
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

  -- the money is back with the customer: this row is not a payment any more,
  -- and the sentence carries the date the screen shows beside it
  if m.refunded_at is not null then
    raise exception 'this transfer was already paid back to the customer on %, so it cannot pay an order',
      to_char(m.refunded_at at time zone 'Africa/Cairo', 'YYYY-MM-DD')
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
  -- delivered, or its cash already in the ledger: the money for this order is
  -- settled, and a wallet payment on it would count the same money twice
  if wallet_order_settled(p_order_id) then
    raise exception 'this order has already been settled' using errcode = '22023';
  end if;
  -- a person deciding is still deciding about money, so the amount has to be
  -- known and it has to be the order's, or a 5 pound message could settle a 500
  -- pound order. A message the parser could not read has no amount, and skipping
  -- the check for it settled the order at whatever it was worth (0270): the
  -- admin now has to say what the transfer was for.
  v_amount := coalesce(m.parsed_amount_piasters, p_amount);
  if v_amount is null then
    raise exception 'this message has no amount the parser could read: say what it was for'
      using errcode = '22023';
  end if;
  if v_amount <> v_order.total_payable then
    raise exception 'this message is for % piasters and the order is %',
      v_amount, v_order.total_payable using errcode = '22023';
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
    values (p_order_id, v_amount, 'confirmed', m.id, 'manual', now());
  end if;

  update inbound_wallet_messages
     set status = 'matched', matched_order_id = p_order_id, matched_at = now(), match_kind = 'manual'
   where id = m.id;

  return jsonb_build_object('ok', true, 'order_id', p_order_id, 'order_code', order_code(p_order_id),
                            'message_id', m.id, 'by', v_admin);
end $$;

create or replace function admin_restore_wallet_message(p_message_id uuid)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  m inbound_wallet_messages%rowtype;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  select * into m from inbound_wallet_messages where id = p_message_id for update;
  if not found then
    raise exception 'message not found' using errcode = 'P0002';
  end if;
  if m.status <> 'dismissed' then
    raise exception 'this message is not dismissed' using errcode = '22023';
  end if;

  -- the money is back with the customer, so there is nothing to put back in the
  -- queue: a row that can never pay an order is a row a person cannot attach,
  -- and the sentence is the one the screen draws with its date
  if m.refunded_at is not null then
    raise exception 'this transfer was already paid back to the customer on %, so it cannot pay an order',
      to_char(m.refunded_at at time zone 'Africa/Cairo', 'YYYY-MM-DD')
      using errcode = '22023';
  end if;

  update inbound_wallet_messages
     set status = 'unmatched', dismissed_by = null, dismissed_reason = null
   where id = m.id;

  return jsonb_build_object('ok', true, 'message_id', m.id);
end $$;

create or replace function admin_wallet_refunds(p_limit int default 100, p_open_only boolean default true)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_limit int := least(greatest(coalesce(p_limit, 100), 1), 300);
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  return jsonb_build_object('rows', coalesce((
    select jsonb_agg(row_json order by owed_at desc, coalesce(row_json ->> 'claimId', row_json ->> 'messageId') desc)
      from (
        select x.owed_at, x.row_json
          from (
            select c.refund_owed_at as owed_at, c.refunded_at,
                   jsonb_build_object(
                     'source', 'claim',
                     'claimId', c.id,
                     'orderId', c.order_id,
                     'orderCode', order_code(c.order_id),
                     'amountPiasters', c.amount_piasters,
                     'confirmedAt', c.confirmed_at,
                     'cancelledAt', o.cancelled_at,
                     'refundOwedAt', c.refund_owed_at,
                     'refundedAt', c.refunded_at,
                     'refundNote', c.refund_note,
                     'messageId', c.inbound_message_id,
                     'reference', m.parsed_reference,
                     'payerWallet', m.parsed_payer_wallet) as row_json
              from wallet_payment_claims c
              join orders o on o.id = c.order_id
              left join inbound_wallet_messages m on m.id = c.inbound_message_id
             where c.refund_owed_at is not null
            union all
            select m.refund_owed_at, m.refunded_at,
                   jsonb_build_object(
                     'source', 'message',
                     'claimId', null,
                     'orderId', coalesce(m.refund_order_id, m.matched_order_id),
                     'orderCode', case when coalesce(m.refund_order_id, m.matched_order_id) is null then null
                                       else order_code(coalesce(m.refund_order_id, m.matched_order_id)) end,
                     'amountPiasters', m.parsed_amount_piasters,
                     'confirmedAt', null,
                     'cancelledAt', o.cancelled_at,
                     'refundOwedAt', m.refund_owed_at,
                     'refundedAt', m.refunded_at,
                     'refundNote', m.refund_note,
                     'messageId', m.id,
                     'reference', m.parsed_reference,
                     'payerWallet', m.parsed_payer_wallet) as row_json
              from inbound_wallet_messages m
              left join orders o on o.id = coalesce(m.refund_order_id, m.matched_order_id)
             where m.refund_owed_at is not null
          ) x
         where not coalesce(p_open_only, true) or x.refunded_at is null
         order by x.owed_at desc, coalesce(x.row_json ->> 'claimId', x.row_json ->> 'messageId') desc
         limit v_limit
      ) y), '[]'::jsonb));
end $$;
