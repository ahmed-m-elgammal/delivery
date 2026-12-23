-- 0278: trying a text again is a new send, not the same one twice.
--
-- "Send again" did not send again. The id the function hands the gateway is
-- derived from the row (wallet-<row>, gateway.ts), and the gateway is documented
-- to keep a supplied id rather than mint one - which is what makes the automatic
-- retry safe, and what made the manual one a lie: the second attempt carried the
-- same id, the gateway answered 409 "already there", the function counted a 409
-- as sent (deliver.ts), and the customer got nothing. The screen, meanwhile, kept
-- saying Not delivered with the button still in front of the admin.
--
-- A row now says which send it is on, send_attempt: 1 for the first, one more
-- each time an admin tries it again. The function puts it in the id, so the first
-- send keeps the id it has always had (wallet-<row>) and every later attempt is
-- its own message (wallet-<row>-r2, -r3). The report the phone sends back names
-- the id it was sent with, and 0277's trigger matches the row on
-- gateway_message_id, so a report for the third attempt moves the row and a late
-- report for the first one cannot: the retry clears the id it is replacing.
--
-- The outbox state and the delivery state are different facts and both are
-- cleared for the new attempt. State is what the cloud answered, delivery_state
-- is what the phone said, and a row that was reported failed is now queued
-- again: delivery_state and delivered_at go back to null, so the screen reads
-- queued from the outbox and can only read delivered from a fresh
-- sms:delivered report. A retry that is never reported on therefore reads "sent,
-- not confirmed", never delivered.
--
-- Two things the old function refused and no longer does. A row the phone
-- reported failed is 'sent' as far as the cloud is concerned, and the old guard
-- turned that into "this message already went out" - the one row the admin most
-- needs to try again. And a row the phone reported delivered is refused now, by
-- name, because that one did arrive.

alter table wallet_payment_sms
  add column if not exists send_attempt int not null default 1 check (send_attempt >= 1);

comment on column wallet_payment_sms.send_attempt is
  'Which send this row is on: 1 for the first, and one more each time an admin tries it again. The function puts it in the id it hands the gateway, so a delivery report names the attempt it belongs to.';

create or replace function admin_retry_wallet_sms(p_id uuid)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  s wallet_payment_sms%rowtype;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  select * into s from wallet_payment_sms where id = p_id for update;
  if not found then
    raise exception 'send not found' using errcode = 'P0002';
  end if;
  if s.delivery_state = 'delivered' then
    raise exception 'the phone already delivered this message' using errcode = '22023';
  end if;
  -- 'sent' is what the cloud answered, not what the customer got. A send the
  -- phone reported failed or cancelled never arrived, so it can be tried again.
  if s.state = 'sent' and coalesce(s.delivery_state, '') not in ('failed', 'cancelled') then
    raise exception 'this message already went out' using errcode = '22023';
  end if;
  if s.phone is null then
    raise exception 'this send has no phone number on the order' using errcode = '22023';
  end if;

  update wallet_payment_sms
     set state = 'pending',
         attempts = 0,
         last_error = null,
         send_attempt = send_attempt + 1,
         delivery_state = null,
         delivered_at = null,
         gateway_message_id = null,
         gateway_state = null,
         sent_at = null,
         body = null
   where id = s.id;

  perform sweep_wallet_payment_sms();

  select * into s from wallet_payment_sms where id = p_id;
  return jsonb_build_object('ok', true, 'id', s.id, 'state', s.state,
                            'attempts', s.attempts, 'sendAttempt', s.send_attempt,
                            'lastError', s.last_error);
end $$;

revoke execute on function admin_retry_wallet_sms(uuid) from public, anon;
grant execute on function admin_retry_wallet_sms(uuid) to authenticated;
