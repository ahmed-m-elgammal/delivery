-- 0244: one SMS to the customer when their money lands, and nothing to the shops.
--
-- Ali's correction, 21 Dec 2026, in his words: the SMS "is just to let the
-- customer that his money arrived to me and your order you made is paid.
-- Nothing to the shops in this flow." So this is not a vendor notification and
-- not a reminder to anybody: it is one short message, sent at the moment the
-- code matches - not when the vendor accepts - because a customer who has just
-- sent money needs to hear that it arrived, not to sit and wonder.
--
-- Why a table again. The send happens in a function, because the gateway's
-- password is a function secret and never a database row. This table is the
-- outbox that function reads, and the claim id is unique in it: one confirmed
-- payment can queue one message and no more, so a retried match, a second
-- re-check from the screen or a sweep that runs twice cannot text the customer
-- twice. The function writes back the words it actually sent.
--
-- The number is the order's own: orders.address_phone is the phone the customer
-- gave for this delivery, and it falls back to their account phone. Never the
-- branch phone - the shops are not told anything in this flow.
create table wallet_payment_sms (
  id uuid primary key default gen_random_uuid(),
  claim_id uuid not null unique references wallet_payment_claims (id) on delete cascade,
  order_id uuid not null references orders (id) on delete cascade,
  phone text,
  order_code text,
  amount_piasters bigint,
  body text,
  state text not null default 'pending'
    check (state in ('pending', 'sending', 'sent', 'failed')),
  attempts int not null default 0 check (attempts >= 0),
  gateway_message_id text,
  gateway_state text,
  last_error text,
  sent_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger wallet_payment_sms_updated_at before update on wallet_payment_sms
  for each row execute function set_updated_at();

create index wallet_payment_sms_outbox on wallet_payment_sms (state, created_at);

alter table wallet_payment_sms enable row level security;
create policy wallet_payment_sms_admin_read on wallet_payment_sms
  for select using (is_admin());
grant select on wallet_payment_sms to anon, authenticated, service_role;

insert into settings (key, value, description) values
  ('wallet_sms_function_url', null, 'Where the wallet-sms function lives; set by the deploy workflow')
on conflict (key) do nothing;

-- The queue row is written by the database, at the moment a claim becomes
-- confirmed, so every path that confirms a payment queues the message: the
-- matcher, the admin's manual attach, and anything added later.
create or replace function queue_wallet_payment_sms() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_order orders%rowtype;
begin
  if new.status <> 'confirmed' or (old.status = 'confirmed') then
    return new;
  end if;

  select * into v_order from orders where id = new.order_id;
  insert into wallet_payment_sms (claim_id, order_id, phone, order_code, amount_piasters)
  values (new.id, new.order_id,
          coalesce(nullif(btrim(v_order.address_phone), ''),
                   (select nullif(btrim(u.phone), '') from users u where u.id = v_order.customer_id)),
          order_code(new.order_id), new.amount_piasters)
  on conflict (claim_id) do nothing;
  return new;
end $$;
create trigger wallet_payment_claims_queue_sms
  after insert or update of status on wallet_payment_claims
  for each row execute function queue_wallet_payment_sms();

-- Hand the due messages to the function, guarded like every other dispatcher
-- here (0047, 0243): no URL, no pg_net or a failed call leaves the row pending
-- and never raises, because a phone that cannot text must not undo a payment.
create or replace function sweep_wallet_payment_sms()
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_url text := nullif(setting_text('wallet_sms_function_url'), '');
  v_row record;
  v_posted int := 0;
  v_requeued int;
begin
  if (select auth.uid()) is not null and not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  -- a row claimed by a call that never came back goes back in the queue while
  -- it still has attempts left
  update wallet_payment_sms
     set state = 'pending', last_error = 'the function did not answer'
   where state = 'sending' and updated_at < now() - interval '5 minutes' and attempts < 3;
  get diagnostics v_requeued = row_count;
  update wallet_payment_sms
     set state = 'failed', last_error = coalesce(last_error, 'gave up after three attempts')
   where state = 'sending' and updated_at < now() - interval '5 minutes' and attempts >= 3;

  -- a send that failed on the gateway's side is worth another try: the function
  -- records 'failed' for any non-2xx, and one 500 or 429 should not be the last
  -- word on telling a customer their money arrived
  update wallet_payment_sms
     set state = 'pending'
   where state = 'failed' and attempts < 3 and phone is not null;

  -- and a row with no phone can never be sent: say so rather than leaving it
  -- pending forever
  update wallet_payment_sms
     set state = 'failed', last_error = coalesce(last_error, 'no phone number on the order')
   where state = 'pending' and phone is null;

  if v_url is not null
     and to_regprocedure('net.http_post(text,jsonb,jsonb,jsonb,integer)') is not null then
    for v_row in
      select s.id from wallet_payment_sms s
       where s.state = 'pending' and s.attempts < 3 and s.phone is not null
       order by s.created_at
       limit 25
       for update skip locked
    loop
      update wallet_payment_sms set state = 'sending', attempts = attempts + 1 where id = v_row.id;
      begin
        execute 'select net.http_post(url := $1, body := $2, '
             || 'headers := ''{"Content-Type": "application/json"}''::jsonb)'
          using v_url, jsonb_build_object('sms_id', v_row.id);
        v_posted := v_posted + 1;
      exception when others then
        update wallet_payment_sms set state = 'pending', last_error = 'dispatch failed' where id = v_row.id;
      end;
    end loop;
  end if;

  return jsonb_build_object('posted', v_posted, 'requeued', v_requeued);
end $$;

revoke execute on function sweep_wallet_payment_sms() from public, anon;
grant execute on function sweep_wallet_payment_sms() to authenticated, service_role;

do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    perform cron.schedule('wallet-payment-sms', '* * * * *',
                          'select public.sweep_wallet_payment_sms()');
  else
    raise notice 'pg_cron is not available here; the wallet payment SMS sweep is not scheduled';
  end if;
end $$;
