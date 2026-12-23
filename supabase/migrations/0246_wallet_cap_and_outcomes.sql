-- 0246: which wallet took the money, how much it can still take, and what
-- happened to each message.
--
-- Ali, 21 Dec 2026, and the split matters:
--
-- THE LEDGER IS PERMANENT. The phone screen is a transaction list: one row per
-- SMS that arrived, with the amount, the sender, the transaction code, the order
-- it paid, the time and the outcome (matched, unmatched, duplicate, waiting).
-- When he moves to a real gateway this is what he reconciles against, so the
-- rows, the outcome and the match to an order are built to stay.
--
-- THE CAP IS A TEMPORARY GUARD. His number takes 60k a day and 200k a month, and
-- a customer shown Vodafone Cash while the wallet is full sends money that
-- cannot arrive. So: two settings, a running total and a switch. No scheduler,
-- no table of wallets, nothing to unwind when a gateway lands.
--
-- THE SECOND NUMBER is on the same handset, two SIMs, and takes over when the
-- first hits 60k; cash on delivery until midnight after that. That is the one
-- reason this file adds anything to the reader: each message has to be
-- attributed to the number that received it, or two wallets feed one pile of
-- money and neither total is right.
--
-- On the instruction's wording: the subscription id is Android's notion. What
-- the gateway actually delivers here is `simNumber` (the slot index, nullable)
-- and `recipient` (the handset's own number, nullable). Those are what is
-- stored; the Android app maps its subscription id to the slot before sending.

-- Which SIM, and which number. Both nullable: old rows predate the columns, and
-- a handset may report neither. A row with neither is still stored and still
-- reaches the ledger - attribution is never a reason to drop a message.
alter table inbound_wallet_messages
  add column if not exists sim_number smallint check (sim_number is null or sim_number >= 0),
  add column if not exists recipient_wallet text;

comment on column inbound_wallet_messages.sim_number is
  'SIM slot the SMS arrived on, from the webhook payload simNumber. Null on rows written before this column, and whenever the phone does not report it. Slot 0 is the main wallet, slot 1 the overflow.';
comment on column inbound_wallet_messages.recipient_wallet is
  'The handset number that received the message, normalised to 01xxxxxxxxx, from the payload recipient. Null when unavailable; sim_number is the fallback attribution.';

insert into settings (key, value, description) values
  ('wallet_daily_cap', '6000000', 'Most one wallet may receive in a day, in piasters (60,000 EGP)'),
  ('wallet_monthly_cap', '20000000', 'Most one wallet may receive in a month, in piasters (200,000 EGP)'),
  ('wallet_overflow_number', 'null'::jsonb, 'The second wallet number, used when the first is full for the day')
on conflict (key) do nothing;

insert into setting_rules (key, kind, min_value, max_value, options, nullable) values
  ('wallet_daily_cap', 'piasters', 0, 100000000, null, false),
  ('wallet_monthly_cap', 'piasters', 0, 1000000000, null, false),
  ('wallet_overflow_number', 'phone', null, null, null, true)
on conflict (key) do nothing;

-- Which wallet a stored message belongs to. The text wins when it names one:
-- the Arabic message says the receiving wallet in full. The English message
-- names only a four-digit account number, so the handset's own number decides,
-- then the SIM slot, then the configured main number. A message that cannot be
-- attributed is still counted against a wallet rather than dropped: the money
-- arrived either way.
create or replace function wallet_of_message(p_payee text, p_recipient text, p_sim smallint)
returns text language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(
    nullif(btrim(p_payee), ''),
    nullif(btrim(p_recipient), ''),
    case when p_sim = 1
         then nullif(btrim(coalesce(setting_text('wallet_overflow_number'), '')), '') end,
    nullif(btrim(coalesce(setting_text('wallet_payment_number'), '')), ''))
$$;

-- What one wallet has taken in today and this month, and whether it can take
-- more. Every incoming message with an amount counts, matched or not: the money
-- reached the wallet whether or not an order claimed it, and the cap is about
-- the wallet. Days and months are Cairo days and months, because that is when
-- Vodafone resets. Delete this function and the two settings when a gateway
-- lands, and nothing else in the schema notices.
create or replace function wallet_cap_status(p_wallet text default null, p_amount bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_wallet text := coalesce(nullif(btrim(p_wallet), ''),
                            nullif(btrim(coalesce(setting_text('wallet_payment_number'), '')), ''));
  v_day_cap bigint := coalesce(setting_num('wallet_daily_cap')::bigint, 6000000);
  v_month_cap bigint := coalesce(setting_num('wallet_monthly_cap')::bigint, 20000000);
  v_day_start timestamptz := date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo';
  v_month_start timestamptz := date_trunc('month', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo';
  v_day bigint;
  v_month bigint;
  v_want bigint := coalesce(p_amount, 0);
begin
  if (select auth.uid()) is null and not is_admin() then
    raise exception 'sign in to read the wallet cap' using errcode = '42501';
  end if;

  select coalesce(sum(m.parsed_amount_piasters), 0) into v_day
    from inbound_wallet_messages m
   where m.kind = 'incoming'
     and m.parsed_amount_piasters is not null
     and wallet_of_message(m.payee_wallet, m.recipient_wallet, m.sim_number) = v_wallet
     and coalesce(m.message_at, m.received_at, m.created_at) >= v_day_start;

  select coalesce(sum(m.parsed_amount_piasters), 0) into v_month
    from inbound_wallet_messages m
   where m.kind = 'incoming'
     and m.parsed_amount_piasters is not null
     and wallet_of_message(m.payee_wallet, m.recipient_wallet, m.sim_number) = v_wallet
     and coalesce(m.message_at, m.received_at, m.created_at) >= v_month_start;

  return jsonb_build_object(
    'wallet', v_wallet,
    'dayReceivedPiasters', v_day,
    'dayCapPiasters', v_day_cap,
    'dayRemainingPiasters', greatest(v_day_cap - v_day, 0),
    'monthReceivedPiasters', v_month,
    'monthCapPiasters', v_month_cap,
    'monthRemainingPiasters', greatest(v_month_cap - v_month, 0),
    'resetsAt', v_day_start + interval '1 day',
    'acceptsAmount', (v_day + v_want <= v_day_cap) and (v_month + v_want <= v_month_cap),
    'acceptsMore', v_day < v_day_cap and v_month < v_month_cap);
end $$;

revoke execute on function wallet_cap_status(text, bigint) from public, anon;
grant execute on function wallet_cap_status(text, bigint) to authenticated;

-- The switch checkout reads: given the amount about to be paid, which number
-- should be shown, or none. Main number first, the overflow second, and a null
-- wallet means cash on delivery - the caller must not offer Vodafone Cash at
-- all. The checkout screen and place_order are not changed here.
create or replace function wallet_checkout_status(p_amount bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_wallets jsonb;
  v_pick text;
  v_month_full boolean;
begin
  if (select auth.uid()) is null and not is_admin() then
    raise exception 'sign in to choose a payment method' using errcode = '42501';
  end if;

  with w as (
    select 1 as priority, nullif(btrim(coalesce(setting_text('wallet_payment_number'), '')), '') as wallet
    union all
    select 2, nullif(btrim(coalesce(setting_text('wallet_overflow_number'), '')), '')
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'wallet', w.wallet,
           'priority', w.priority,
           'status', wallet_cap_status(w.wallet, p_amount)) order by w.priority), '[]'::jsonb)
    into v_wallets
    from w
   where w.wallet is not null;

  select (x ->> 'wallet') into v_pick
    from jsonb_array_elements(v_wallets) x
   where (x -> 'status' ->> 'acceptsAmount')::boolean
   order by (x ->> 'priority')::int
   limit 1;

  -- which limit is the one that stopped him, so the screen can say it plainly
  -- instead of leaving him to work it out: the month is the long one, and a full
  -- month means cash on delivery for days, not hours.
  select coalesce(bool_and((x -> 'status' ->> 'monthReceivedPiasters')::bigint
                           >= (x -> 'status' ->> 'monthCapPiasters')::bigint), false)
    into v_month_full
    from jsonb_array_elements(v_wallets) x;

  return jsonb_build_object(
    'wallet', v_pick,
    'offersWallet', v_pick is not null,
    'reason', case
                when v_pick is not null then 'ok'
                when v_month_full then 'both_full_for_month'
                else 'both_full_for_day'
              end,
    'wallets', v_wallets);
end $$;

revoke execute on function wallet_checkout_status(bigint) from public, anon;
grant execute on function wallet_checkout_status(bigint) to authenticated;

-- The ledger: one row per message, with the outcome it is in. The outcomes are
-- Ali's four - matched, unmatched, duplicate, waiting for an order - plus
-- dismissed, because a message an admin threw away is not one of the four and
-- hiding it would make the list disagree with itself.
--
--   matched    it is the proof of payment for one order
--   duplicate  another message with the same transaction code already paid an
--              order: a second copy of money we already counted
--   waiting    a readable payment that no order has claimed yet
--   unmatched  a message nobody could read, or one missing a field: the queue
--   dismissed  an admin looked and said it is not ours
drop function if exists admin_wallet_inbound(text, int, text);
create or replace function admin_wallet_inbound(
  p_outcome text default null,
  p_limit int default 100,
  p_template text default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_outcome text := nullif(p_outcome, '');
  v_limit int := least(greatest(coalesce(p_limit, 100), 1), 300);
  v_template text := nullif(p_template, '');
  v_rows jsonb;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if v_outcome is not null
     and v_outcome not in ('matched', 'unmatched', 'duplicate', 'waiting', 'dismissed') then
    raise exception 'unknown outcome %', v_outcome using errcode = '22023';
  end if;
  if v_template is not null and v_template not in ('arabic', 'english', 'unknown') then
    raise exception 'unknown template %', v_template using errcode = '22023';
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
        'template', coalesce(m.parse_template, 'unknown'),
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
        'wallet', wallet_of_message(m.payee_wallet, m.recipient_wallet, m.sim_number),
        'simNumber', m.sim_number,
        'recipientWallet', m.recipient_wallet,
        'balancePiasters', m.parsed_balance_piasters,
        'reference', m.parsed_reference,
        'chain', wallet_balance_chain(m.id),
        'outcome', o.outcome,
        'status', m.status,
        'matchKind', m.match_kind,
        'matchedOrderId', m.matched_order_id,
        'matchedOrderCode', case when m.matched_order_id is null then null
                                 else order_code(m.matched_order_id) end,
        'matchedAt', m.matched_at,
        'dismissedReason', m.dismissed_reason,
        'createdAt', m.created_at) as row_json
    from inbound_wallet_messages m
    cross join lateral (
      select case
        when m.status = 'matched' then 'matched'
        when m.status = 'dismissed' then 'dismissed'
        when m.parsed_reference is not null and exists (
          select 1 from inbound_wallet_messages d
           where d.parsed_reference = m.parsed_reference and d.status = 'matched' and d.id <> m.id)
          then 'duplicate'
        when m.parse_status = 'parsed' then 'waiting'
        else 'unmatched'
      end as outcome) o
    where (v_outcome is null or o.outcome = v_outcome)
      and (v_template is null or coalesce(m.parse_template, 'unknown') = v_template)
    order by coalesce(m.message_at, m.received_at, m.created_at) desc
    limit v_limit
  ) rows;

  return jsonb_build_object('outcome', v_outcome, 'template', v_template, 'rows', v_rows);
end $$;

revoke execute on function admin_wallet_inbound(text, int, text) from public, anon;
grant execute on function admin_wallet_inbound(text, int, text) to authenticated;
