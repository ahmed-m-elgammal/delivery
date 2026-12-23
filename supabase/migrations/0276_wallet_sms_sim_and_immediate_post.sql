-- 0276: the confirmation carries the SIM that took the money, and leaves at once.
--
-- Two defects on the same path, both found by a compatibility check against the
-- adopted phone app.
--
-- 1. THE SEND HAD NO SIM. The adopted app refuses any send without simNumber -
-- its SimSelector throws "simNumber is required" - and the vendor cloud accepts
-- the job with a 202 anyway, so the function recorded "sent" while the customer
-- received nothing. The server is the only side that knows which wallet took
-- the money: it is on the inbound message that confirmed the payment (0246). So
-- the queue row carries it now, the function sends it, and a row with none
-- sends from the main SIM (1), which is what a single-SIM handset needs.
--
-- 2. THE ONE-MINUTE TICK WAS THE WAIT. A confirmation is written by this
-- trigger and then left for sweep_wallet_payment_sms() (0244) to post once a
-- minute, so the typical outbound wait was about 35 seconds and the tick alone
-- was up to 60. The trigger posts the row the moment it is written, and the
-- sweep stays exactly what it was: the retry, and the recovery for a row a call
-- claimed and never came back for.
--
-- The honest caveat, because it is the whole reason the sweep stays: the post
-- can fire before this transaction commits, and the function then reads nothing
-- and answers "skipped". The row is still pending, so the next sweep posts it.
-- The failure mode degrades to the old behaviour - up to a minute - and never
-- loses a text.
--
-- Calling twice is safe by construction: the function's claim is a conditional
-- update (wallet-sms/store.ts: pending -> sending), so only the caller that wins
-- it sends, and a duplicate POST carries the same gateway id.

alter table wallet_payment_sms
  add column if not exists sim_number smallint check (sim_number is null or sim_number >= 1);

comment on column wallet_payment_sms.sim_number is
  'The SIM the money arrived on, copied from the inbound message that confirmed the payment: 1 is the main wallet, 2 the overflow. The phone refuses a send without one, so the function always sends one and falls back to 1 when this is null.';

create or replace function queue_wallet_payment_sms() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_order orders%rowtype;
  v_phone text;
  v_sim smallint;
  v_sms_id uuid;
  v_url text;
begin
  if new.status <> 'confirmed' or (old.status = 'confirmed') then
    return new;
  end if;
  -- the flag. A payment confirmed while it is off is still recorded - the claim,
  -- the message and the order all keep it - but the customer is not texted.
  if not coalesce(setting_bool('wallet_customer_payments_enabled'), false) then
    return new;
  end if;

  select * into v_order from orders where id = new.order_id;
  v_phone := coalesce(nullif(btrim(v_order.address_phone), ''),
                      (select nullif(btrim(u.phone), '')
                         from users u where u.id = v_order.customer_id));
  -- the SIM that took this money, from the message that confirmed it. A manual
  -- attach and the matcher both land here with inbound_message_id set, so both
  -- carry it.
  select m.sim_number into v_sim
    from inbound_wallet_messages m
   where m.id = new.inbound_message_id;
  -- a stored 0 is "the phone did not say" (0275) and this column refuses it, so
  -- it becomes no slot at all and the function sends from the main SIM. A check
  -- constraint that raised here would take the payment down with it.
  if v_sim is not null and v_sim < 1 then
    v_sim := null;
  end if;

  insert into wallet_payment_sms
    (claim_id, order_id, phone, order_code, amount_piasters, sim_number)
  values (new.id, new.order_id, v_phone, order_code(new.order_id),
          new.amount_piasters, v_sim)
  on conflict (claim_id) do nothing
  returning id into v_sms_id;

  -- already queued by an earlier confirmation of the same claim, or no number to
  -- text: the sweep is where both are recorded as what they are
  if v_sms_id is null or v_phone is null then
    return new;
  end if;

  -- Call the function now. Guarded like every other dispatcher here (0047,
  -- 0243, 0244): no URL or no pg_net is not an error, and a failed post never
  -- raises, because a phone that cannot text must not undo a payment.
  v_url := nullif(setting_text('wallet_sms_function_url'), '');
  if v_url is not null
     and to_regprocedure('net.http_post(text,jsonb,jsonb,jsonb,integer)') is not null then
    begin
      execute 'select net.http_post(url := $1, body := $2, '
           || 'headers := ''{"Content-Type": "application/json"}''::jsonb)'
        using v_url, jsonb_build_object('sms_id', v_sms_id);
    exception when others then
      -- the row is still pending, so the sweep posts it on its next tick
      null;
    end;
  end if;

  return new;
end $$;
