-- 0297: money Ali owes a customer lands in the customer's balance.
--
-- 0260 and 0262 already decide when a refund is owed, on two kinds of row: a
-- wallet claim whose order was cancelled or refused after the money arrived,
-- and a transfer that arrived for no order at all. Until now the only way to
-- clear either was for Ali to send the money back by hand.
--
-- From here the money goes to the customer's balance instead, which is Ali's
-- design: he sees it in his profile, he can spend it on a later order, or he
-- can ask for it back in cash (0284). The refund row is marked discharged at
-- the same moment, with the note saying where it went - otherwise it stays on
-- Ali's open list and he sends the same money twice.
--
-- Two exceptions, both deliberate:
--
--   * Card. Money paid by card goes back to the card, never to the balance
--     (Egyptian consumer law 181/2018 art. 40: the same method it was paid by,
--     and a card refund is the chargeback-safe direction). No card is offered
--     today, so this is the guard that keeps the rule true when one is.
--   * Money with no customer behind it. A transfer from a stranger's wallet
--     has nobody to credit, so it stays on Ali's cash list and he sends it back
--     the way it came.
--
-- What this file does NOT do: it does not credit a balance for an order that
-- was paid FROM the balance. That refund is 0286's, because the money never
-- left the balance and the row that reverses it belongs with the row that
-- spent it.

-- The credit itself. Answers true when it wrote a row, false when this source
-- had already been credited - the same call twice is a no-op, which is what
-- makes it safe from a trigger that can fire more than once.
create or replace function customer_balance_credit(
  p_user uuid,
  p_amount bigint,
  p_reason text,
  p_source_kind text,
  p_source_id uuid,
  p_order_id uuid default null,
  p_note text default null)
returns boolean
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_id uuid;
begin
  if p_user is null or coalesce(p_amount, 0) <= 0 then
    return false;
  end if;

  insert into customer_balance_entries
    (user_id, amount_piasters, reason, source_kind, source_id, order_id, note)
  values (p_user, p_amount, p_reason, p_source_kind, p_source_id, p_order_id,
          nullif(btrim(coalesce(p_note, '')), ''))
  on conflict (source_kind, source_id, reason) where source_id is not null
  do nothing
  returning id into v_id;

  if v_id is null then
    return false;
  end if;

  -- He is told the moment the money lands, and the message carries the amount
  -- and where to find the way back out. The app draws the words; the row says
  -- which text and which numbers (AGENTS.md rule 2).
  insert into notifications (user_id, order_id, type, text_key, params)
  values (p_user, p_order_id, 'wallet_credit', 'wallet.credit_landed',
          jsonb_build_object('amountPiasters', p_amount,
                             'balancePiasters', customer_balance_piasters(p_user)));
  return true;
end $$;

revoke execute on function customer_balance_credit(uuid, bigint, text, text, uuid, uuid, text)
  from public, anon, authenticated;
grant execute on function customer_balance_credit(uuid, bigint, text, text, uuid, uuid, text)
  to service_role;

-- Does this order's money go back to a card? Read from the order's own method,
-- so a method added later inherits the rule instead of needing an edit here.
create or replace function balance_refund_goes_to_card(p_order_id uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((select o.payment_method = 'card' from orders o where o.id = p_order_id), false)
$$;

revoke execute on function balance_refund_goes_to_card(uuid) from public, anon, authenticated;
grant execute on function balance_refund_goes_to_card(uuid) to service_role;

-- 1. A paid wallet claim whose order is gone. The customer is the order's own,
-- and the amount is what the claim says arrived.
create or replace function wallet_claim_refund_credits_balance() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_customer uuid;
begin
  if new.refund_owed_at is null or old.refund_owed_at is not null then
    return new;
  end if;

  select o.customer_id into v_customer from orders o where o.id = new.order_id;
  if v_customer is null then
    return new;
  end if;
  if balance_refund_goes_to_card(new.order_id) then
    return new;
  end if;

  if customer_balance_credit(v_customer, new.amount_piasters, 'refund_order',
                             'claim', new.id, new.order_id,
                             'order ' || coalesce(order_code(new.order_id), '')) then
    -- discharged: the money is in his balance, so it is off Ali's cash list.
    -- refunded_at is "the money was handed back", and the note says how.
    update wallet_payment_claims
       set refunded_at = now(),
           refund_note = 'credited to the customer balance'
     where id = new.id;
  end if;
  return new;
end $$;

drop trigger if exists wallet_payment_claims_credit_the_balance on wallet_payment_claims;
create trigger wallet_payment_claims_credit_the_balance
  after update of refund_owed_at on wallet_payment_claims
  for each row execute function wallet_claim_refund_credits_balance();

-- 2. A transfer that arrived for no order. It is credited only when it names
-- the customer it was meant for; money from a stranger stays on the cash list,
-- because there is nobody to give it to.
create or replace function wallet_message_refund_credits_balance() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_order uuid := coalesce(new.refund_order_id, new.matched_order_id);
  v_customer uuid;
begin
  if new.refund_owed_at is null or old.refund_owed_at is not null then
    return new;
  end if;
  if v_order is null then
    return new;
  end if;

  select o.customer_id into v_customer from orders o where o.id = v_order;
  if v_customer is null or balance_refund_goes_to_card(v_order) then
    return new;
  end if;

  if customer_balance_credit(v_customer, new.parsed_amount_piasters, 'refund_message',
                             'message', new.id, v_order,
                             'transfer with no order') then
    update inbound_wallet_messages
       set refunded_at = now(),
           refund_note = 'credited to the customer balance'
     where id = new.id;
  end if;
  return new;
end $$;

drop trigger if exists inbound_wallet_messages_credit_the_balance on inbound_wallet_messages;
create trigger inbound_wallet_messages_credit_the_balance
  after update of refund_owed_at on inbound_wallet_messages
  for each row execute function wallet_message_refund_credits_balance();

-- 3. The refund the balance owes itself is 0286's: an order paid from the
-- balance and then cancelled or refused gets its money back as a new credit
-- row. This file only records the rule's home so the reader is not left
-- wondering why a balance-paid order is not handled here.
comment on table customer_balance_entries is
  'The customer refund balance as an append-only list of movements. The balance is sum(amount_piasters) for one user and is never stored anywhere. Credits come from 0297 (money Ali owes) and 0299 (a balance-paid order that was cancelled or refused); debits from 0298 (a withdrawal) and 0299 (paying an order).';
