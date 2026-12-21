-- 0246: which wallet took the money, how much it can still take, and what
-- happened to each message.
--
-- Ali, 21 Dec 2026, and the split matters:
--
-- THE LEDGER IS PERMANENT. The phone screen is a transaction list: one row per
-- SMS that arrived, with the amount, the sender, the transaction code, the order
-- it paid, the time and the outcome. When he moves to a real gateway this is
-- what he reconciles against, so the rows, the outcome and the match to an order
-- are built to stay.
--
-- THE CAP IS A TEMPORARY GUARD. His number takes 60k a day and 200k a month, and
-- a customer shown Vodafone Cash while the wallet is full sends money that
-- cannot arrive. So: two settings, a running total and a switch. No scheduler,
-- no table of wallets, nothing to unwind when a gateway lands.
--
-- THE SECOND NUMBER is on the same handset, two SIMs, and takes over when the
-- first hits 60k; cash on delivery until midnight after that.
--
-- On the instruction's wording: the subscription id is Android's notion. What
-- the gateway delivers here is `simNumber` (the slot index, nullable) and
-- `recipient` (the handset's own number, nullable). Those are what is stored.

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

-- The wallet is resolved once, when the row is written, and stored: the chain
-- and the cap both read messages by it, and a function of settings cannot be a
-- generated column. wallet_of_message is defined in 0238, where the chain
-- needed it first.
create or replace function inbound_wallet_sets_wallet() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  new.wallet := wallet_of_message(new.payee_wallet, new.recipient_wallet, new.sim_number);
  return new;
end $$;

create trigger inbound_wallet_messages_sets_wallet_insert
  before insert on inbound_wallet_messages
  for each row execute function inbound_wallet_sets_wallet();

-- a row's wallet changes when the fields it is derived from change: a message
-- stored before the handset reported its number gets one the moment it does
create trigger inbound_wallet_messages_sets_wallet_update
  before update of payee_wallet, recipient_wallet, sim_number on inbound_wallet_messages
  for each row execute function inbound_wallet_sets_wallet();

update inbound_wallet_messages
   set wallet = wallet_of_message(payee_wallet, recipient_wallet, sim_number)
 where wallet is distinct from wallet_of_message(payee_wallet, recipient_wallet, sim_number);

-- What one wallet has taken in today and this month, and whether it can take
-- more. One scan of the month's rows for that wallet, not one per figure. Every
-- incoming message with an amount counts, matched or not: the money reached the
-- wallet whether or not an order claimed it, and the cap is about the wallet.
-- Days and months are Cairo days and months, because that is when Vodafone
-- resets. Delete this function and the three settings when a gateway lands, and
-- nothing else in the schema notices.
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

  select coalesce(sum(m.parsed_amount_piasters)
                    filter (where coalesce(m.message_at, m.received_at, m.created_at) >= v_day_start), 0),
         coalesce(sum(m.parsed_amount_piasters), 0)
    into v_day, v_month
    from inbound_wallet_messages m
   -- a message we could not attribute might have landed in this wallet, so it
   -- counts against this wallet too. Counting it against the main number only
   -- would let the overflow be offered past its cap, which is the direction
   -- where a customer sends money that cannot arrive.
   where (m.wallet = v_wallet or m.wallet is null)
     and m.kind = 'incoming'
     and m.parsed_amount_piasters is not null
     and coalesce(m.message_at, m.received_at, m.created_at) >= v_month_start;

  return jsonb_build_object(
    'wallet', v_wallet,
    'dayReceivedPiasters', v_day,
    'dayCapPiasters', v_day_cap,
    'dayRemainingPiasters', greatest(v_day_cap - v_day, 0),
    'monthReceivedPiasters', v_month,
    'monthCapPiasters', v_month_cap,
    'monthRemainingPiasters', greatest(v_month_cap - v_month, 0),
    -- the next Cairo midnight, not this instant plus a day: the two nights the
    -- clocks change are not twenty-four hours long
    'resetsAt', date_trunc('day', (now() at time zone 'Africa/Cairo') + interval '1 day') at time zone 'Africa/Cairo',
    -- a null amount asks "is there room for anything", which is a question about
    -- acceptsMore, not about accepting zero
    'acceptsAmount', case when p_amount is null then v_day < v_day_cap and v_month < v_month_cap
                          else (v_day + v_want <= v_day_cap) and (v_month + v_want <= v_month_cap) end,
    'acceptsMore', v_day < v_day_cap and v_month < v_month_cap);
end $$;

revoke execute on function wallet_cap_status(text, bigint) from public, anon;
grant execute on function wallet_cap_status(text, bigint) to authenticated;

-- The switch checkout reads: given the amount about to be paid, which number
-- should be shown, or none. Main number first, the overflow second, and a null
-- wallet means cash on delivery - the caller must not offer Vodafone Cash at
-- all. Both wallets are totalled in one scan, because this runs on every
-- checkout. The screen and place_order are not changed here.
create or replace function wallet_checkout_status(p_amount bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_day_cap bigint := coalesce(setting_num('wallet_daily_cap')::bigint, 6000000);
  v_month_cap bigint := coalesce(setting_num('wallet_monthly_cap')::bigint, 20000000);
  v_wallets jsonb;
  v_pick text;
  v_month_full boolean;
  v_some_month_full boolean;
begin
  if (select auth.uid()) is null and not is_admin() then
    raise exception 'sign in to choose a payment method' using errcode = '42501';
  end if;

  with bounds as (
    select date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo' as day_start,
           date_trunc('month', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo' as month_start
  ), w as (
    select 1 as priority, nullif(btrim(coalesce(setting_text('wallet_payment_number'), '')), '') as wallet
    union all
    select 2, nullif(btrim(coalesce(setting_text('wallet_overflow_number'), '')), '')
  ), sums as (
    select w.priority, w.wallet,
           coalesce(sum(m.parsed_amount_piasters)
                     filter (where coalesce(m.message_at, m.received_at, m.created_at) >= b.day_start), 0) as day,
           coalesce(sum(m.parsed_amount_piasters), 0) as month
      from w cross join bounds b
      left join inbound_wallet_messages m
        on (m.wallet = w.wallet or m.wallet is null)
       and m.kind = 'incoming'
       and m.parsed_amount_piasters is not null
       and coalesce(m.message_at, m.received_at, m.created_at) >= b.month_start
     where w.wallet is not null
     group by w.priority, w.wallet
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'wallet', s.wallet,
           'priority', s.priority,
           'dayReceivedPiasters', s.day,
           'monthReceivedPiasters', s.month,
           'dayRemainingPiasters', greatest(v_day_cap - s.day, 0),
           'monthRemainingPiasters', greatest(v_month_cap - s.month, 0),
           'acceptsAmount', case when p_amount is null then s.day < v_day_cap and s.month < v_month_cap
                                 else s.day + p_amount <= v_day_cap and s.month + p_amount <= v_month_cap end,
           'acceptsMore', s.day < v_day_cap and s.month < v_month_cap,
           'monthFull', s.month >= v_month_cap) order by s.priority), '[]'::jsonb)
    into v_wallets
    from sums s;

  select (x ->> 'wallet') into v_pick
    from jsonb_array_elements(v_wallets) x
   where (x ->> 'acceptsAmount')::boolean
   order by (x ->> 'priority')::int
   limit 1;

  select coalesce(bool_and((x ->> 'monthFull')::boolean), false),
         coalesce(bool_or((x ->> 'monthFull')::boolean), false)
    into v_month_full, v_some_month_full
    from jsonb_array_elements(v_wallets) x;

  return jsonb_build_object(
    'wallet', v_pick,
    'offersWallet', v_pick is not null,
    'reason', case
                when v_pick is not null then 'ok'
                when v_month_full then 'both_full_for_month'
                -- one number is out for the month and the other only for the
                -- day: the day one comes back at midnight, and saying "both are
                -- full for the month" would be a lie in the other direction
                when v_some_month_full then 'one_out_for_month'
                else 'both_full_for_day'
              end,
    'enabled', coalesce(setting_bool('wallet_customer_payments_enabled'), false),
    'wallets', v_wallets);
end $$;

revoke execute on function wallet_checkout_status(bigint) from public, anon;
grant execute on function wallet_checkout_status(bigint) to authenticated;

-- The ledger: one row per message, with the outcome it is in.
--
--   matched    it is the proof of payment for one order
--   duplicate  the same transaction code already paid an order: a second copy
--              of money we already counted
--   waiting    a readable payment that no order has claimed yet
--   unmatched  a message nobody could read, or one missing a field: the queue
--   outgoing   the sender's own copy of a transfer out of their wallet; it is
--              evidence, never a payment, and must not sit in the queue
--   dismissed  an admin looked and said it is not ours
--
-- The outcome is decided in one place and filtered on before the limit, so a
-- filtered list does not read the table to throw most of it away. The balance
-- chain is deliberately absent: it costs a query per row and the screen does not
-- show it.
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
  v_main text := nullif(btrim(coalesce(setting_text('wallet_payment_number'), '')), '');
  v_overflow text := nullif(btrim(coalesce(setting_text('wallet_overflow_number'), '')), '');
  v_rows jsonb;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if v_outcome is not null
     and v_outcome not in ('matched', 'unmatched', 'duplicate', 'waiting', 'outgoing', 'dismissed', 'refund') then
    raise exception 'unknown outcome %', v_outcome using errcode = '22023';
  end if;
  if v_template is not null and v_template not in ('arabic', 'english', 'unknown') then
    raise exception 'unknown template %', v_template using errcode = '22023';
  end if;

  select coalesce(jsonb_agg(row_json order by at desc), '[]'::jsonb) into v_rows
  from (
    select
      r.at,
      jsonb_build_object(
        'id', r.id,
        'deviceId', r.device_id,
        'messageId', r.message_id,
        'kind', r.kind,
        'template', r.template,
        'senderId', r.sender_id,
        'rawText', r.raw_text,
        'receivedAt', r.received_at,
        'messageAt', r.message_at,
        'parseStatus', r.parse_status,
        'parseNotes', r.parse_notes,
        'amountPiasters', r.parsed_amount_piasters,
        'payerWallet', r.parsed_payer_wallet,
        'payerName', r.parsed_payer_name,
        'payeeWallet', r.payee_wallet,
        'wallet', r.wallet,
        'walletUnconfigured', r.wallet is not null
                               and r.wallet is distinct from v_main
                               and r.wallet is distinct from v_overflow,
        'simNumber', r.sim_number,
        'recipientWallet', r.recipient_wallet,
        'balancePiasters', r.parsed_balance_piasters,
        'reference', r.parsed_reference,
        'outcome', r.outcome,
        'status', r.status,
        'matchKind', r.match_kind,
        'matchedOrderId', r.matched_order_id,
        'matchedOrderCode', case when r.matched_order_id is null then null
                                 else order_code(r.matched_order_id) end,
        'matchedAt', r.matched_at,
        'dismissedReason', r.dismissed_reason,
        'createdAt', r.created_at) as row_json
    from (
      select
        m.*,
        coalesce(m.parse_template, 'unknown') as template,
        coalesce(m.message_at, m.received_at, m.created_at) as at,
        case
          -- a payment whose order was then cancelled is money in the wallet and
          -- nobody's order: a refund owed, and the ledger has to say so
          when m.status = 'matched' and exists (
            select 1 from orders o where o.id = m.matched_order_id and o.cancelled_at is not null)
            then 'refund'
          when m.status = 'matched' then 'matched'
          when m.status = 'dismissed' then 'dismissed'
          when m.kind = 'outgoing' then 'outgoing'
          when m.parsed_reference is not null and exists (
            select 1 from inbound_wallet_messages d
             where d.parsed_reference = m.parsed_reference and d.status = 'matched' and d.id <> m.id)
            then 'duplicate'
          when m.parse_status = 'parsed' then 'waiting'
          else 'unmatched'
        end as outcome
      from inbound_wallet_messages m
    ) r
    where (v_outcome is null or r.outcome = v_outcome)
      and (v_template is null or r.template = v_template)
    order by r.at desc
    limit v_limit
  ) rows;

  return jsonb_build_object('outcome', v_outcome, 'template', v_template, 'rows', v_rows);
end $$;

revoke execute on function admin_wallet_inbound(text, int, text) from public, anon;
grant execute on function admin_wallet_inbound(text, int, text) to authenticated;
