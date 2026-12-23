-- 0282: the refund sweep stops calling a second copy of an SMS money owed back,
-- and stops taking a message off a person's desk.
--
-- 0262 wrote wallet_message_refund_owed as the one place that decides a transfer
-- is money we are holding for nobody. Its own comment says the rule: "a message
-- queued for a person is not a refund yet: a person may still attach it". The
-- body never checked that, and 0274's sweep then called it for every unmatched
-- message older than the wait, so two kinds of row were flagged as refunds:
--
--   * a second copy of an SMS whose first copy already paid an order. The code
--     is the identity of the money (0237's unique index on a matched
--     reference), the ledger already calls that row 'duplicate', and Ali was
--     still shown it in the refund list as money to send back.
--   * a message the matcher left in the queue for a person to look at - the
--     balance did not chain, or two orders claim the same code. The refund flag
--     moves the row out of that person's 'waiting' filter and into a list of
--     money to send back, while the payment it belongs to is still live.
--
-- Two checks, and the rest of 0262's body unchanged: no other message with this
-- reference may have paid, and no live claim may still be able to take it. Both
-- are the same question the matcher asks, and neither invents a new answer - the
-- refund list keeps the rows that really are owed back, including the late
-- payment it traces to the order its code names.
--
-- What is deliberately not changed: a row flagged before this migration stays
-- flagged. This is a guard on the decision, not a data migration, and the flag
-- is cleared by the match that turns the row into a payment (0262's trigger).

create or replace function wallet_message_refund_owed(p_message_id uuid) returns boolean
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  m inbound_wallet_messages%rowtype;
  v_order uuid;
begin
  select * into m from inbound_wallet_messages where id = p_message_id for update;
  if not found then
    return false;
  end if;
  if m.status <> 'unmatched' or m.kind <> 'incoming' or m.parse_status <> 'parsed'
     or m.parsed_amount_piasters is null or m.parsed_amount_piasters <= 0 then
    return false;
  end if;
  if m.refund_owed_at is not null then
    return true;
  end if;

  -- 1. a second copy of the same transfer is not money we are holding: the first
  -- copy already paid an order, and the ledger labels this one 'duplicate'
  -- (0262). Flagging it here put a paid transfer on the refund list.
  if m.parsed_reference is not null and exists (
       select 1 from inbound_wallet_messages o
        where o.parsed_reference = m.parsed_reference
          and o.status = 'matched' and o.id <> m.id) then
    return false;
  end if;

  -- 2. a message a live claim could still take is queued for a person, not money
  -- owed back: the balance did not chain, or two orders claim this code, and
  -- whoever looks at it may still attach it. The claim's own deadline ends this
  -- hold on its own, so a message never stays in the queue because of a claim
  -- that is already over.
  if exists (
       select 1 from wallet_payment_claims c
         join orders o on o.id = c.order_id
        where c.status = 'declared'
          and (c.expires_at is null or c.expires_at > now())
          and o.cancelled_at is null
          and c.amount_piasters = m.parsed_amount_piasters
          and (c.declared_reference = m.parsed_reference
               or (m.parsed_payer_wallet is not null
                   and c.declared_payer_wallet = m.parsed_payer_wallet))) then
    return false;
  end if;

  -- the late payment: the customer transferred before the deadline and the SMS
  -- arrived after it, so the claim expired and its order was cancelled before
  -- the message landed. The code still names the order, which is what makes this
  -- a refund Ali can trace rather than money from nobody.
  select c.order_id into v_order
    from wallet_payment_claims c
   where c.status in ('expired', 'cancelled')
     and case when m.parsed_reference is not null
              then c.declared_reference = m.parsed_reference
              else c.declared_payer_wallet = m.parsed_payer_wallet
                   and c.amount_piasters = m.parsed_amount_piasters end
   order by c.expires_at desc nulls last
   limit 1;

  -- money that is merely early is not a refund: the customer may still declare
  -- the payment for a live order, and the flag would clear again the moment it
  -- matched. Only money that can no longer be a payment for anything counts: it
  -- names an order that is over, or it has been waiting longer than an order
  -- waits.
  if v_order is null
     and coalesce(m.message_at, m.received_at, m.created_at)
         > now() - make_interval(mins => coalesce(setting_num('wallet_payment_wait_min')::int, 15)) then
    return false;
  end if;

  update inbound_wallet_messages
     set refund_owed_at = now(), refund_order_id = v_order
   where id = m.id;
  return true;
end $$;

revoke execute on function wallet_message_refund_owed(uuid) from public, anon, authenticated;
grant execute on function wallet_message_refund_owed(uuid) to service_role;
