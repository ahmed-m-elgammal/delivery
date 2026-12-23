-- 0281: the admin's two calls treat refunded money as spent.
--
-- 0262 added inbound_wallet_messages.refunded_at and the call that writes it
-- (admin_wallet_message_refund_done: "I have sent this one back"). Nothing ever
-- read it. So the two admin calls that put a message back into play could still
-- use money that had already gone back to the customer:
--
--   attach  - an admin could attach a refunded transfer to an order and settle
--             it. The order is paid, the customer already has the money, and
--             the shop and the rider are paid out of the difference.
--   restore - a dismissed message that had been refunded could be put back in
--             the queue, where it looks like a payment waiting for an order.
--
-- The matcher says the same thing in its own words (0280): a refunded message is
-- skipped, never matched. These two are the same rule at the two places a person
-- can overrule the matcher, and they refuse rather than answer, because the
-- caller is an admin who has to be told why.
--
-- The refusal is the sentence the admin screen already knows how to draw, with
-- the date it draws beside it: web/src/features/admin-wallet/domain/
-- wallet-refusals.ts maps on "paid back" and reads the date out of the sentence,
-- and its dictionary has a line for the case where no date can be read. A
-- sentence of our own invention would be matched by the general "already" arm
-- instead, and the screen would say the message had already been decided and
-- drop the date - which is the one fact the admin needs to check the refund.
--
-- The date is ISO, not "23 Dec 2026": the screen puts the server's words inside
-- a sentence that exists in Arabic and in English, and an English month inside
-- an Arabic sentence is the kind of detail that reads as a bug. 2026-12-23 needs
-- no month name in either language.
--
-- Attach also refuses an order that is already settled (wallet_order_settled,
-- 0260). An order whose claim expired is no longer held, so it can be delivered
-- and settled while its claim sits there; attaching a transfer to it afterwards
-- counts the same money twice, once as cash at the door and once as a wallet
-- payment. The screen has that sentence too ("already been settled").
--
-- Both bodies are otherwise 0270's and 0252's, unchanged.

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

revoke execute on function admin_attach_wallet_message(uuid, uuid, bigint) from public, anon;
grant execute on function admin_attach_wallet_message(uuid, uuid, bigint) to authenticated;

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

revoke execute on function admin_restore_wallet_message(uuid) from public, anon;
grant execute on function admin_restore_wallet_message(uuid) to authenticated;
