-- 0270: a message the parser could not read cannot settle an order by itself.
--
-- QA, 21 Dec 2026, item G. admin_attach_wallet_message skipped the amount check
-- when parsed_amount_piasters was null, so an admin could attach an unreadable
-- message and it settled the order at the order's own total: the person deciding
-- was told nothing about what the transfer was worth.
--
-- The admin path stays, because a person is exactly who should be able to attach
-- a message the parser could not read. It now requires the amount to be said:
-- the parsed one when there is one, otherwise a value the admin supplies. The
-- body is 0239's with that check added.

drop function if exists admin_attach_wallet_message(uuid, uuid);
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
  -- the money was handed back to the customer's balance (0282, 0284), so this
  -- transfer is spent whatever amount it carries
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


-- the new signature needs the same grant the old one had, or the three-argument
-- function is executable by public
revoke execute on function admin_attach_wallet_message(uuid, uuid, bigint) from public, anon;
grant execute on function admin_attach_wallet_message(uuid, uuid, bigint) to authenticated;
