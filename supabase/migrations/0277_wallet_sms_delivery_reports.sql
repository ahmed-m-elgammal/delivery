-- 0277: what the phone says happened to a message we asked it to send.
--
-- Until now the webhook answered 200 to sms:sent, sms:delivered and sms:failed
-- and stored nothing, so "sent" in wallet_payment_sms only ever meant the cloud
-- accepted the job. A message the app refused to send - no simNumber, no credit,
-- a dead SIM - looked exactly like one the customer received. That is how the
-- missing-simNumber defect stayed invisible: the row said sent, the customer
-- said nothing arrived, and there was no data in between to prove either.
--
-- Two things here. The events themselves, one row per (device, message, event),
-- so the gateway's retries and a multipart message's per-part delivery are the
-- same row rather than a second one; and the ledger row's own delivery_state,
-- moved by the event whose message id is the id we sent with. That id is ours:
-- the function hands the gateway `wallet-<row>` and the gateway uses a supplied
-- id rather than minting one, so a report names our row.
--
-- A row that stays null in delivery_state is a send the phone never reported,
-- which is the state the missing-SIM messages sat in.

create table wallet_payment_sms_events (
  id uuid primary key default gen_random_uuid(),
  device_id text not null,
  message_id text not null,
  event text not null
    check (event in ('sms:sent', 'sms:delivered', 'sms:failed', 'sms:cancelled')),
  sim_number smallint check (sim_number is null or sim_number >= 1),
  recipient text,
  reason text,
  occurred_at timestamptz,
  webhook_event_id text,
  created_at timestamptz not null default now(),
  unique (device_id, message_id, event)
);
create index wallet_payment_sms_events_message on wallet_payment_sms_events (message_id);

alter table wallet_payment_sms
  add column if not exists delivery_state text
    check (delivery_state is null or delivery_state in ('sent', 'delivered', 'failed', 'cancelled')),
  add column if not exists delivered_at timestamptz;

comment on column wallet_payment_sms.delivery_state is
  'What the phone last said about this message: sent, delivered, failed or cancelled. Null means the phone has not reported, which is where a send that never left the phone stays.';
comment on column wallet_payment_sms.delivered_at is
  'When the carrier confirmed delivery, from the phone''s sms:delivered event. Null until it arrives.';

create or replace function wallet_sms_event_marks_sms() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  update wallet_payment_sms
     set delivery_state = case new.event
                            when 'sms:sent' then 'sent'
                            when 'sms:delivered' then 'delivered'
                            when 'sms:failed' then 'failed'
                            when 'sms:cancelled' then 'cancelled'
                          end,
         delivered_at = case when new.event = 'sms:delivered'
                             then coalesce(new.occurred_at, now())
                             else delivered_at end,
         -- the phone's own reason, kept next to the send it belongs to. The
         -- row's state does not move: the cloud did accept the job, and that
         -- is what state records.
         last_error = case when new.event = 'sms:failed'
                           then coalesce(nullif(btrim(new.reason), ''), last_error)
                           else last_error end
   where gateway_message_id = new.message_id;
  return new;
end $$;

create trigger wallet_payment_sms_events_mark
  after insert on wallet_payment_sms_events
  for each row execute function wallet_sms_event_marks_sms();

alter table wallet_payment_sms_events enable row level security;
create policy wallet_payment_sms_events_admin_read on wallet_payment_sms_events
  for select using (is_admin());
grant select on wallet_payment_sms_events to anon, authenticated, service_role;
