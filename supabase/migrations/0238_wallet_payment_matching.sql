-- 0238: what a customer says they paid with, and the decision that a message
-- in 0237 is the payment for one order.
--
-- Two tables of truth, kept apart on purpose.
--
-- inbound_wallet_messages (0237) is what the money did: the wallet texted us,
-- and the text says how much, from which number, with which transaction number
-- and what the balance became. It is evidence.
--
-- wallet_payment_claims (here) is what a person said they would do: this order
-- will be paid from this wallet, and/or with this transaction number. It is a
-- claim, and a claim is not money. Matching is the act of joining the two, and
-- only a match makes an order paid.
--
-- Why not a payment method on orders. orders.payment_method is check
-- constrained to 'cash' (0006) and AGENTS.md rule 6 says cash on delivery only
-- with no online payment code in v1. Wallet payments are not switched on for
-- customers, so nothing here touches that column, the order lifecycle or the
-- existing payment flags: an order is "still unpaid" in this design when it has
-- no confirmed claim, which is a fact about this table and nothing else. When
-- Ali decides to open wallet payments, the checkout field writes a claim and
-- the order flow reads one; neither exists yet.
--
-- The order of the locks, because the order is the design:
--
-- 1. The typed transaction number. Ali's two real samples (21 Dec 2026) show
--    رقم العملية is the same twelve digits on the sender's copy and on ours:
--    027097061332 both sides, same amount, same minute. So a customer can read
--    the number out of their own SMS and type it, and the match is exact and
--    one-to-one. This is the primary path and it needs no window: if the number
--    matches and the amount matches, it is that transfer.
-- 2. The declared payer wallet, the amount, and the twenty minute window. This
--    is for the customer who cannot find the number in their SMS. Weaker by
--    construction: two orders of the same value from the same wallet inside
--    twenty minutes are indistinguishable, so two candidates is a queue, never
--    a guess.
-- 3. The balance chain, as a veto and never as a match. Every incoming message
--    states OUR balance after the transfer, so consecutive messages from the
--    same wallet must differ by exactly the amount that came in. A message that
--    does not chain is a message whose arithmetic we cannot explain: it stays
--    in the queue even when 1 or 2 would have picked it. No previous message
--    means the chain is unknown, not broken - the first message of the day has
--    nothing behind it - and that is allowed to match on 1 or 2.
--
-- The predecessor has to be within a day, or the chain is unknown rather than
-- broken: a wallet that was quiet for two days has a balance we cannot predict
-- from the last message we hold, and calling that "broken" would queue every
-- first payment of the morning for a person to look at.
--
-- The chain is kept on the wallet that received the money, not on the payer.
-- The balance in the text is the payee's balance, so it moves for every payer
-- in turn; chaining on the sender would compare our balance to our balance
-- across different people's transfers and call every one of them broken. The
-- outgoing sample is excluded for the same reason: its balance is the sender's
-- own wallet, and the two are not comparable.

create table wallet_payment_claims (
  id uuid primary key default gen_random_uuid(),
  -- one claim per order: a second declaration replaces the first, it does not
  -- sit beside it, because an order can only be paid once
  order_id uuid not null unique references orders (id) on delete cascade,
  -- digits only, as typed minus spaces and dashes. The length is a range rather
  -- than exactly twelve: the twelve is what one wallet printed in one sample,
  -- and a check that refuses a valid number is worse than one that stores it.
  declared_reference text check (declared_reference is null or declared_reference ~ '^[0-9]{6,20}$'),
  declared_payer_wallet text check (declared_payer_wallet is null or declared_payer_wallet ~ '^[0-9]{6,20}$'),
  -- the order total when the claim was made, in piasters; matching compares
  -- against this rather than the live total, so an edit after payment cannot
  -- move the goalposts under a message that already arrived
  amount_piasters bigint not null check (amount_piasters > 0),
  status text not null default 'declared' check (status in ('declared', 'confirmed', 'cancelled')),
  inbound_message_id uuid unique references inbound_wallet_messages (id),
  match_kind text check (match_kind in ('reference', 'wallet_window', 'manual')),
  confirmed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint wallet_payment_claims_confirmed_shape check (
    (status = 'confirmed') = (confirmed_at is not null and inbound_message_id is not null and match_kind is not null))
);
create trigger wallet_payment_claims_updated_at before update on wallet_payment_claims
  for each row execute function set_updated_at();

create index wallet_payment_claims_reference
  on wallet_payment_claims (declared_reference) where status = 'declared';
create index wallet_payment_claims_wallet
  on wallet_payment_claims (declared_payer_wallet) where status = 'declared';

alter table wallet_payment_claims enable row level security;

-- a customer reads their own order's claim; an admin reads every claim
create policy wallet_payment_claims_read on wallet_payment_claims
  for select using (
    is_admin() or exists (select 1 from orders o where o.id = order_id and o.customer_id = (select auth.uid())));
-- No client writes it: the claim is written by declare_wallet_payment (0239)
-- and confirmed by the matcher above, both of which run with the service role.

grant select on wallet_payment_claims to anon, authenticated, service_role;

-- The third lock. 'ok' when the previous message from the same wallet plus this
-- amount equals the balance this message states, 'broken' when it does not,
-- 'unknown' when there is no previous message or a field is missing.
-- Which wallet a message belongs to. Defined here because the chain needs it,
-- and used by everything downstream: the message text first (the Arabic message
-- names the receiving wallet in full), then the handset's own number from the
-- payload, then the SIM slot, then the configured main number. A message that
-- cannot be attributed still counts against a wallet rather than being dropped:
-- the money arrived either way.
create or replace function wallet_of_message(p_payee text, p_recipient text, p_sim smallint)
returns text language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(
    nullif(btrim(p_payee), ''),
    nullif(btrim(p_recipient), ''),
    case when p_sim = 1
         then nullif(btrim(coalesce(setting_text('wallet_overflow_number'), '')), '') end,
    nullif(btrim(coalesce(setting_text('wallet_payment_number'), '')), ''))
$$;

create or replace function wallet_balance_chain(p_message_id uuid)
returns text
language sql stable security definer set search_path = public, pg_temp as $$
  with m as (
    select id, wallet, parsed_amount_piasters, parsed_balance_piasters,
           coalesce(message_at, received_at, created_at) as at
    from inbound_wallet_messages
    where id = p_message_id and kind = 'incoming'
  ), prev as (
    select p.parsed_balance_piasters, coalesce(p.message_at, p.received_at, p.created_at) as at
    from inbound_wallet_messages p, m
    where p.kind = 'incoming'
      and p.id <> m.id
      and p.parsed_balance_piasters is not null
      -- the same wallet, decided by wallet_of_message and stored on the row.
      -- Grouping on the device would chain the two wallets of one handset
      -- against each other, which is exactly the case 0246 exists for.
      and p.wallet = m.wallet
      and coalesce(p.message_at, p.received_at, p.created_at) < m.at
      -- only a message close enough behind this one can be its predecessor. A
      -- gap of more than a day means the balance may have moved in messages we
      -- never saw, so the chain is unknown there, not broken: unknown is the
      -- honest answer to "we cannot see what happened", and broken is reserved
      -- for arithmetic that contradicts itself.
      and coalesce(p.message_at, p.received_at, p.created_at) > m.at - interval '24 hours'
    order by coalesce(p.message_at, p.received_at, p.created_at) desc, p.id desc
    limit 1
  ), gap as (
    -- a message between the predecessor and this one that states no balance. We
    -- cannot see what moved in it, so the chain is unknown there, never broken.
    select 1
    from inbound_wallet_messages g, m, prev
    where g.kind = 'incoming'
      and g.id <> m.id
      and g.wallet = m.wallet
      and g.parsed_balance_piasters is null
      and coalesce(g.message_at, g.received_at, g.created_at) > prev.at
      and coalesce(g.message_at, g.received_at, g.created_at) < m.at
  )
  select case
    when not exists (select 1 from m) then 'unknown'
    when (select parsed_balance_piasters from m) is null then 'unknown'
    when (select parsed_amount_piasters from m) is null then 'unknown'
    when not exists (select 1 from prev) then 'unknown'
    -- a message in between with no balance means we cannot say what happened
    when exists (select 1 from gap) then 'unknown'
    when (select parsed_balance_piasters from prev) + (select parsed_amount_piasters from m)
         = (select parsed_balance_piasters from m) then 'ok'
    else 'broken'
  end
$$;

-- One message in, one decision out. Called by the wallet-webhook function right
-- after it stores a message, and by the admin screen's attach when a person
-- decides by hand (that path is 0239).
--
-- Answers with the outcome rather than raising, because the caller is a webhook
-- that has already accepted the message: a matching problem must leave the row
-- in the queue, never fail the delivery and make the phone retry a message it
-- already delivered. Locks the message row first, so two calls for one message
-- cannot both decide.
create or replace function match_wallet_message(p_message_id uuid)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  m inbound_wallet_messages%rowtype;
  v_claim_id uuid;
  v_candidates int;
  v_kind text;
  v_chain text;
  v_order uuid;
  v_at timestamptz;
begin
  select * into m from inbound_wallet_messages where id = p_message_id for update;
  if not found then
    return jsonb_build_object('result', 'missing');
  end if;
  if m.status <> 'unmatched' then
    return jsonb_build_object('result', 'skipped', 'why', 'already_' || m.status);
  end if;
  -- the money went back to the customer's balance (0282, 0284): the transfer is
  -- spent, and matching it again would pay an order with money the customer
  -- already has
  if m.refunded_at is not null then
    return jsonb_build_object('result', 'queued', 'why', 'refunded');
  end if;
  if m.kind <> 'incoming' then
    return jsonb_build_object('result', 'skipped', 'why', 'not_an_incoming_transfer');
  end if;
  if m.parsed_amount_piasters is null then
    return jsonb_build_object('result', 'queued', 'why', 'no_amount');
  end if;
  -- only a message the parser read completely can pay an order on its own. A
  -- partial row is missing a field, and 0237 says such a row never auto-matches.
  if m.parse_status <> 'parsed' then
    return jsonb_build_object('result', 'queued', 'why', 'not_read_completely');
  end if;
  -- and a code that already paid something is spent: this is the second copy of
  -- the same transfer, and it must never settle a second order.
  if m.parsed_reference is not null and exists (
       select 1 from inbound_wallet_messages o
        where o.parsed_reference = m.parsed_reference and o.status = 'matched' and o.id <> m.id) then
    return jsonb_build_object('result', 'queued', 'why', 'reference_already_paid');
  end if;

  v_at := coalesce(m.message_at, m.received_at, m.created_at);

  -- the deadline is decided here, where the match is decided, and not only by
  -- the sweep: a claim whose wait has run out is expired now, and its order goes
  -- back to the sweep to cancel. A message that arrives after that stays
  -- unmatched and reaches the queue, which is where a late payer is handled.
  update wallet_payment_claims c
     set status = 'expired'
   where c.status = 'declared' and c.expires_at is not null and c.expires_at <= now()
     and (c.declared_reference = m.parsed_reference
          or (m.parsed_payer_wallet is not null and c.declared_payer_wallet = m.parsed_payer_wallet));

  -- 1. the typed transaction number, exact or nothing
  if m.parsed_reference is not null then
    select count(*), (array_agg(c.id))[1] into v_candidates, v_claim_id
    from wallet_payment_claims c
    join orders o on o.id = c.order_id
    where c.status = 'declared'
      and c.declared_reference = m.parsed_reference
      and c.amount_piasters = m.parsed_amount_piasters
      -- an order that was cancelled is not waiting for anything: its money is a
      -- refund owed, and the message belongs in the queue where a person sees it
      and o.cancelled_at is null;
    if v_candidates > 1 then
      return jsonb_build_object('result', 'queued', 'why', 'several_orders_claim_this_reference',
                                'candidates', v_candidates);
    end if;
    if v_candidates = 1 then
      v_kind := 'reference';
    end if;
  end if;

  -- 2. the declared wallet, the amount and the twenty minutes, for the customer
  -- who could not find the number. Only claims with no reference: a claim that
  -- named a number and did not match it is not the same transfer, it is the
  -- wrong one.
  if v_claim_id is null then
    if m.parsed_payer_wallet is not null then
      select count(*), (array_agg(c.id))[1] into v_candidates, v_claim_id
      from wallet_payment_claims c
      join orders o on o.id = c.order_id
      where c.status = 'declared'
        and c.declared_reference is null
        and c.declared_payer_wallet = m.parsed_payer_wallet
        and c.amount_piasters = m.parsed_amount_piasters
        and o.cancelled_at is null
        -- the window runs from the order to the message, not to now(): the same
        -- message must decide the same way whenever it is replayed
        and o.placed_at <= v_at
        and o.placed_at > v_at - interval '20 minutes';
      if v_candidates > 1 then
        return jsonb_build_object('result', 'queued', 'why', 'several_orders_share_this_wallet_and_amount',
                                  'candidates', v_candidates);
      end if;
      if v_candidates = 1 then
        v_kind := 'wallet_window';
      end if;
    end if;
  end if;

  if v_claim_id is null then
    return jsonb_build_object('result', 'queued', 'why', 'no_candidate');
  end if;

  -- 3. the balance has to have moved by exactly the amount
  v_chain := wallet_balance_chain(m.id);
  if v_chain = 'broken' then
    return jsonb_build_object('result', 'queued', 'why', 'balance_does_not_chain', 'claim', v_claim_id);
  end if;

  update wallet_payment_claims
     set status = 'confirmed', inbound_message_id = m.id, match_kind = v_kind, confirmed_at = now()
   where id = v_claim_id and status = 'declared'
   returning order_id into v_order;
  if v_order is null then
    return jsonb_build_object('result', 'queued', 'why', 'the_claim_was_taken');
  end if;

  update inbound_wallet_messages
     set status = 'matched', matched_order_id = v_order, matched_at = now(), match_kind = v_kind
   where id = m.id;

  return jsonb_build_object('result', 'matched', 'order_id', v_order, 'kind', v_kind, 'chain', v_chain);
end $$;

-- The webhook stores a whole envelope at once, and asking for one decision per
-- round trip made a burst of messages a burst of HTTP calls before the phone got
-- its 200. One call, the same decisions, in the same order.
create or replace function match_wallet_messages(p_ids uuid[])
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_id uuid;
  v_out jsonb := '[]'::jsonb;
begin
  foreach v_id in array coalesce(p_ids, array[]::uuid[]) loop
    v_out := v_out || jsonb_build_array(match_wallet_message(v_id));
  end loop;
  return jsonb_build_object('decisions', v_out);
end $$;

revoke execute on function match_wallet_messages(uuid[]) from public, anon, authenticated;
grant execute on function match_wallet_messages(uuid[]) to service_role;
revoke execute on function wallet_balance_chain(uuid) from public, anon, authenticated;
revoke execute on function match_wallet_message(uuid) from public, anon, authenticated;
grant execute on function wallet_balance_chain(uuid) to service_role;
grant execute on function match_wallet_message(uuid) to service_role;
