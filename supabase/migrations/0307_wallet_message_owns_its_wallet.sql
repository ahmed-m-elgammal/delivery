-- 0307: a wallet message belongs to a wallet, and the chain reads that wallet.
--
-- 0237, 0245 and 0246 already landed on the shared project, so their text stays
-- exactly as it landed and the change comes here instead: a recorded migration
-- is never re-applied, and a file that says something different from the
-- database is a lie every later test measures.
--
-- What this carries from those three: the wallet column the chain and the cap
-- both read, the two indexes that read it, the uniqueness of a transaction
-- code, the route index the filter can actually use, the trigger function that
-- writes a row's wallet, and the backfill for the rows already stored.

alter table inbound_wallet_messages
  add column if not exists wallet text;

comment on column inbound_wallet_messages.wallet is
  'Which of our wallet numbers this message belongs to, decided by wallet_of_message from the text, the handset number and the SIM slot. A column rather than an expression because it depends on settings.';

-- the chain and the cap both read a message by the wallet it belongs to
drop index if exists inbound_wallet_messages_chain;
create index inbound_wallet_messages_chain
  on inbound_wallet_messages (wallet, coalesce(message_at, received_at, created_at));

-- the transaction code is the identity of the money: one transfer, one payment.
-- The retry key on the envelope stops the same envelope twice, but the same SMS
-- can arrive again with a fresh messageId, and without this a second order for
-- the same amount could be settled by money already spent.
create unique index if not exists inbound_wallet_messages_reference_once
  on inbound_wallet_messages (parsed_reference)
  where parsed_reference is not null and status = 'matched';

-- the filter reads coalesce(parse_template,'unknown'), so index the expression:
-- a row written before the column existed must answer an 'unknown' filter
drop index if exists inbound_wallet_messages_route;
create index if not exists inbound_wallet_messages_route
  on inbound_wallet_messages ((coalesce(parse_template, 'unknown')), status);

-- The wallet is resolved once, when the row is written, and stored: the chain
-- and the cap both read messages by it, and a function of settings cannot be a
-- generated column.
create or replace function inbound_wallet_sets_wallet() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  new.wallet := wallet_of_message(new.payee_wallet, new.recipient_wallet, new.sim_number);
  return new;
end $$;

drop trigger if exists inbound_wallet_messages_sets_wallet_insert on inbound_wallet_messages;
create trigger inbound_wallet_messages_sets_wallet_insert
  before insert on inbound_wallet_messages
  for each row execute function inbound_wallet_sets_wallet();

-- a row's wallet changes when the fields it is derived from change: a message
-- stored before the handset reported its number gets one the moment it does
drop trigger if exists inbound_wallet_messages_sets_wallet_update on inbound_wallet_messages;
create trigger inbound_wallet_messages_sets_wallet_update
  before update of payee_wallet, recipient_wallet, sim_number on inbound_wallet_messages
  for each row execute function inbound_wallet_sets_wallet();

-- the rows already stored get the wallet the trigger would have written
update inbound_wallet_messages
   set wallet = wallet_of_message(payee_wallet, recipient_wallet, sim_number)
 where wallet is distinct from wallet_of_message(payee_wallet, recipient_wallet, sim_number);
