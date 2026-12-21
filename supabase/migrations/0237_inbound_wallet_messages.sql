-- 0237: every message the wallet phone receives, kept verbatim.
--
-- Why this exists. A customer pays a Vodafone Cash wallet, the wallet texts the
-- shop's phone, and that text is the only proof the money arrived: there is no
-- merchant API, no callback and no settlement file. The phone runs
-- android-sms-gateway in cloud mode (Supabase cannot reach a phone on a shop
-- network) and posts each incoming SMS to the wallet-webhook function, which
-- verifies the gateway's HMAC and inserts the row here. Nothing else may write
-- this table: the function uses the service role, and no client policy exists.
--
-- The raw text is never dropped. The parsed columns are what the Vodafone Cash
-- parser made of it (supabase/functions/wallet-webhook/vodafone.ts), and they
-- are a reading of the message, not a replacement for it: a parser fix has to
-- be replayable over the archive, and the admin queue has to show the admin the
-- message the money actually arrived on, not our summary of it.
--
-- Why the identity is (device_id, message_id). The gateway builds one envelope
-- per message and reuses it verbatim across retries - 14 by default, doubling
-- from ten seconds, roughly two days - so a retry repeats the same pair. A
-- message id on its own is not identity: the docs say the ids are only unique
-- per device, and a device swap reuses them. The unique constraint below is
-- what turns a retry into a no-op instead of a second row, which is also why
-- the function inserts with ignore-duplicates rather than checking first.
--
-- Status is the message's own life, not the order's:
--   unmatched - it parsed and no order claimed it (this is the admin queue)
--   matched   - it is the proof of payment for exactly one order
--   dismissed - an admin looked and said it is not a payment for us
-- A matched message is never re-matched: one transfer cannot pay two orders.

create table inbound_wallet_messages (
  id uuid primary key default gen_random_uuid(),
  device_id text not null,
  message_id text not null,
  -- the envelope's own id and the webhook registration it arrived for, kept so
  -- a disputed message can be traced back to one delivery attempt
  webhook_event_id text,
  webhook_id text,
  -- incoming is a transfer into our wallet, outgoing is the sender's copy of
  -- their own transfer (it carries THEIR balance, never ours), unknown is
  -- anything else the phone received
  kind text not null default 'unknown' check (kind in ('incoming', 'outgoing', 'unknown')),
  -- the SMS sender as the phone reports it, and the wallet that received the
  -- money as the text names it
  sender_id text,
  payee_wallet text,
  -- which of our wallet numbers this message belongs to, written on insert by
  -- 0246 from the text, the handset number and the SIM slot. A column rather
  -- than an expression because it depends on settings, and both the balance
  -- chain and the cap read messages by it.
  wallet text,
  raw_text text not null,
  -- the device's clock, from the webhook payload
  received_at timestamptz,
  -- money in piasters, like every other amount in this schema
  parsed_amount_piasters bigint check (parsed_amount_piasters is null or parsed_amount_piasters > 0),
  parsed_payer_wallet text,
  parsed_payer_name text,
  parsed_balance_piasters bigint,
  -- the رقم العملية in the message; the number a customer reads out of their
  -- own SMS and types at checkout
  parsed_reference text,
  -- the operation time written inside the message, which is the wallet's clock
  -- and not the phone's
  message_at timestamptz,
  -- parsed: every field the design needs was found. partial: it is a transfer
  -- but a field is missing, so it can never auto-match and goes to the queue.
  -- unparsed: not a message this parser understands.
  parse_status text not null default 'unparsed' check (parse_status in ('parsed', 'partial', 'unparsed')),
  -- which fields were missing, as an array of names, so the queue can say why
  parse_notes jsonb not null default '[]'::jsonb,
  status text not null default 'unmatched' check (status in ('unmatched', 'matched', 'dismissed')),
  matched_order_id uuid references orders (id),
  matched_at timestamptz,
  match_kind text check (match_kind in ('reference', 'wallet_window', 'manual')),
  dismissed_by uuid references users (id),
  dismissed_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint inbound_wallet_messages_retry_key unique (device_id, message_id),
  constraint inbound_wallet_messages_matched_shape check (
    (status = 'matched') = (matched_order_id is not null and match_kind is not null)),
  constraint inbound_wallet_messages_dismissed_shape check (
    status <> 'dismissed' or dismissed_by is not null)
);
create trigger inbound_wallet_messages_updated_at before update on inbound_wallet_messages
  for each row execute function set_updated_at();

-- one message can only ever be the proof for one order
create unique index inbound_wallet_messages_order_once
  on inbound_wallet_messages (matched_order_id)
  where matched_order_id is not null;

-- The index above keeps two rows off one order. This keeps one row off a second
-- order: an update can move a matched message to another order without ever
-- touching the index, and a payment that quietly changes hands is the one thing
-- this table exists to make impossible.
create or replace function inbound_wallet_message_keeps_its_order() returns trigger
language plpgsql as $$
begin
  if old.matched_order_id is not null and new.matched_order_id is distinct from old.matched_order_id then
    raise exception 'this message already pays order %', old.matched_order_id using errcode = '23514';
  end if;
  return new;
end $$;
create trigger inbound_wallet_messages_keeps_its_order
  before update on inbound_wallet_messages
  for each row execute function inbound_wallet_message_keeps_its_order();
-- The transaction code is the identity of the money: one transfer, one payment.
-- The retry key above stops the same envelope being stored twice, but the same
-- SMS can arrive again with a fresh messageId (a reinstall, a re-synced inbox),
-- and without this index a second order for the same amount could claim the
-- second copy and be settled by money already spent.
create unique index inbound_wallet_messages_reference_once
  on inbound_wallet_messages (parsed_reference)
  where parsed_reference is not null and status = 'matched';

-- the queue reads the unmatched rows, newest first
create index inbound_wallet_messages_queue
  on inbound_wallet_messages (status, coalesce(message_at, received_at, created_at) desc);
-- the primary match looks a typed reference up, and the fallback looks a payer up
create index inbound_wallet_messages_reference on inbound_wallet_messages (parsed_reference);
create index inbound_wallet_messages_payer on inbound_wallet_messages (parsed_payer_wallet);
-- the balance chain and the cap both read messages by the wallet they belong
-- to. That wallet is written on insert by 0246, because it is a function of the
-- message text, the handset number and the SIM slot, and a function of settings
-- cannot be a generated column.
create index inbound_wallet_messages_chain
  on inbound_wallet_messages (wallet, coalesce(message_at, received_at, created_at));

alter table inbound_wallet_messages enable row level security;

-- admins read the queue through the screen; nobody else reads it at all, and
-- no client writes it (the function does, with the service role, which is not
-- subject to RLS)
create policy inbound_wallet_messages_admin_read on inbound_wallet_messages
  for select using (is_admin());

grant select on inbound_wallet_messages to anon, authenticated, service_role;
