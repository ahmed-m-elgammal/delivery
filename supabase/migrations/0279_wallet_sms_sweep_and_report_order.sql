-- 0279: the sweep asks, the function sends, and a report never moves a row
-- backwards.
--
-- Three defects, found in review of 0276/0277/0278, that together meant the
-- confirmation could not arrive and, when it did, could be un-said.
--
-- 1. THE SWEEP COULD NEVER SEND. It marked a row 'sending' and then posted it
-- (0244), and wallet-sms only takes a row that is still 'pending' (store.ts): so
-- every post from the sweep lost its own claim, was skipped, and the five-minute
-- stale rule put it back - three times, until the sweep wrote 'failed, gave up
-- after three attempts' on a message that had never been attempted. Only the
-- on-arrival post (0276) could send, and admin_retry_wallet_sms, which calls the
-- sweep, could do nothing. The sweep asks now and does not take the row: the
-- function wins the claim itself, which is the one thing that authorises a send,
-- and the attempt is counted when the row leaves 'sending' rather than when the
-- post is made, so a post nobody answered does not spend one.
--
-- 2. A DEAD FUNCTION IS STILL COUNTED. With no pre-claim a row stays 'pending'
-- while a broken function never answers, so the stale rule above - which looks
-- at 'sending' - would never fire and the sweep would post it forever. A row
-- still 'pending' five minutes after it last changed is a post nobody answered:
-- that is one attempt, and after three of them it is failed, with the same words
-- the sweep used before.
--
-- 3. A REPORT COULD MOVE A ROW BACKWARDS. 0277's trigger took the last event to
-- arrive as the truth, whatever it said. A retried sms:sent landing after
-- sms:delivered drew "Sent" over a delivered message, and an sms:failed landing
-- after it set 'failed' - which re-enables "Send again" and the retry function
-- allows it, so the customer is texted a second time. A multipart message with
-- one part delivered and one failed does that on its own. The state is monotonic
-- now: it never leaves delivered, and an event older than the one that last
-- moved it is ignored. The phone's failure reason is still kept - it is the one
-- fact a failed part carries - without moving the state.
--
-- A retry is also refused while a send is in flight (state 'sending'): it used to
-- pass the 'sent' guard, which moved the row to its second send while the first
-- one was still out, so two messages went to the customer. And the function's
-- write-back is conditional on the row still being the send it answered, so an
-- attempt that finishes late cannot write its id over the attempt that replaced
-- it.

alter table wallet_payment_sms
  add column if not exists delivery_state_at timestamptz;

comment on column wallet_payment_sms.delivery_state_at is
  'When the event that set delivery_state happened, from the phone. The next event has to be at least this late to move the state, so a report that arrives out of order cannot walk it backwards.';

-- 0277's trigger looks a row up by the gateway id on every delivery event; the
-- outbox grows, and the lookup should not read all of it.
create index if not exists wallet_payment_sms_gateway_message
  on wallet_payment_sms (gateway_message_id)
  where gateway_message_id is not null;

-- The attempt is counted when the row leaves 'sending': the function answered
-- (sent or failed), or the sweep took back a claim nobody answered. Claiming
-- itself costs nothing, so a function that dies before sending does not spend
-- the customer's three tries.
create or replace function wallet_sms_attempt_counts() returns trigger
language plpgsql as $$
begin
  if old.state = 'sending' and new.state is distinct from 'sending' then
    new.attempts := old.attempts + 1;
  end if;
  return new;
end $$;

create trigger wallet_payment_sms_attempt_counts
  before update on wallet_payment_sms
  for each row execute function wallet_sms_attempt_counts();

create or replace function wallet_sms_event_marks_sms() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_at timestamptz := coalesce(new.occurred_at, now());
  v_next text := case new.event
                   when 'sms:sent' then 'sent'
                   when 'sms:delivered' then 'delivered'
                   when 'sms:failed' then 'failed'
                   when 'sms:cancelled' then 'cancelled'
                 end;
begin
  -- the phone's own reason for a failure is kept whether or not it moves the
  -- state: a part that failed is worth reading even on a message that arrived
  update wallet_payment_sms
     set last_error = coalesce(nullif(btrim(new.reason), ''), last_error)
   where gateway_message_id = new.message_id
     and new.event = 'sms:failed';

  -- and the state only moves forward. Delivered is the end of it: a later
  -- failure is a second part, not a message that did not arrive, and saying
  -- otherwise re-arms the retry that texts the customer again.
  update wallet_payment_sms
     set delivery_state = v_next,
         delivery_state_at = v_at,
         delivered_at = case when new.event = 'sms:delivered' then v_at else delivered_at end
   where gateway_message_id = new.message_id
     and coalesce(delivery_state, '') <> 'delivered'
     and (delivery_state_at is null or v_at >= delivery_state_at);
  return new;
end $$;

create or replace function sweep_wallet_payment_sms()
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_url text := nullif(setting_text('wallet_sms_function_url'), '');
  v_row record;
  v_posted int := 0;
  v_requeued int;
  v_unanswered int;
begin
  if (select auth.uid()) is not null and not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  -- a row claimed by a call that never came back goes back in the queue while
  -- it still has attempts left; leaving 'sending' is what counts the attempt
  update wallet_payment_sms
     set state = 'pending', last_error = 'the function did not answer'
   where state = 'sending' and updated_at < now() - interval '5 minutes' and attempts < 3;
  get diagnostics v_requeued = row_count;
  update wallet_payment_sms
     set state = 'failed', last_error = coalesce(last_error, 'gave up after three attempts')
   where state = 'sending' and updated_at < now() - interval '5 minutes' and attempts >= 3;

  -- a post nobody answered: the row is still pending five minutes after it last
  -- changed, which means no claim and no answer came back. That is an attempt.
  update wallet_payment_sms
     set attempts = attempts + 1, last_error = 'the function did not answer'
   where state = 'pending' and attempts < 3 and phone is not null
     and updated_at < now() - interval '5 minutes';
  get diagnostics v_unanswered = row_count;
  update wallet_payment_sms
     set state = 'failed', last_error = coalesce(last_error, 'gave up after three attempts')
   where state = 'pending' and attempts >= 3 and phone is not null;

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
      -- asked, not taken: the function's conditional update (pending -> sending)
      -- is the lock, and it is the only thing that lets a message go out
      begin
        execute 'select net.http_post(url := $1, body := $2, '
             || 'headers := ''{"Content-Type": "application/json"}''::jsonb)'
          using v_url, jsonb_build_object('sms_id', v_row.id);
        v_posted := v_posted + 1;
      exception when others then
        -- the row is still pending, so the next tick asks again
        null;
      end;
    end loop;
  end if;

  return jsonb_build_object('posted', v_posted, 'requeued', v_requeued,
                            'unanswered', v_unanswered);
end $$;

revoke execute on function sweep_wallet_payment_sms() from public, anon;
grant execute on function sweep_wallet_payment_sms() to authenticated, service_role;

-- the retry, with the in-flight send refused. A row in 'sending' is out right
-- now: moving it to its second send while the first is still on its way is how
-- a customer gets the same text twice.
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
  if s.state = 'sending' then
    raise exception 'this message is being sent right now' using errcode = '22023';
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
         delivery_state_at = null,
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
