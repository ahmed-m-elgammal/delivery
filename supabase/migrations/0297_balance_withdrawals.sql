-- 0297: asking for the money back, and the promise of 24 to 48 hours.
--
-- Ali, 21 Dec 2026: "in that screen he asks for a refund, and he gets it within
-- 24 to 48 hours". The law allows seven days (consumer law 181/2018 art. 43),
-- so the promise is well inside it; what has to be true is that a request can
-- never be forgotten and can never be paid twice.
--
-- The money leaves the balance the moment he asks, not when Ali sends it. That
-- is the only order that cannot go wrong: if the balance kept the money while
-- the request was open, he could spend it at checkout and then be sent the same
-- money again. So the request writes its debit row in the same transaction, and
-- a request that cannot be sent (a wrong number) puts it back with a credit.
--
-- No minimum. Refusing a small withdrawal is a legal risk, and Ali ruled the
-- amount is the customer's to ask for.

create table if not exists customer_balance_withdrawals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users (id) on delete cascade,
  amount_piasters bigint not null check (amount_piasters > 0),
  -- where to send it. A method code, not a sentence: vodafone_cash today.
  method text not null default 'vodafone_cash' check (method in ('vodafone_cash')),
  destination text not null check (destination ~ '^01[0125][0-9]{8}$'),
  status text not null default 'requested' check (status in ('requested', 'sent', 'cancelled')),
  requested_at timestamptz not null default now(),
  sent_at timestamptz,
  sent_by uuid references users (id),
  cancelled_at timestamptz,
  cancel_reason text,
  note text,
  -- the balance row this request wrote, so the money and the request can never
  -- point at different amounts
  debit_entry_id uuid references customer_balance_entries (id),
  constraint customer_balance_withdrawals_sent_shape check (
    (status = 'sent') = (sent_at is not null and sent_by is not null)),
  constraint customer_balance_withdrawals_cancelled_shape check (
    status <> 'cancelled' or cancelled_at is not null)
);

comment on table customer_balance_withdrawals is
  'A customer asking for his balance back in cash. Tracked from the request until an admin marks it sent, so it cannot be forgotten or paid twice.';

create index if not exists customer_balance_withdrawals_open
  on customer_balance_withdrawals (requested_at) where status = 'requested';
create index if not exists customer_balance_withdrawals_mine
  on customer_balance_withdrawals (user_id, requested_at desc);

alter table customer_balance_withdrawals enable row level security;

drop policy if exists customer_balance_withdrawals_read on customer_balance_withdrawals;
create policy customer_balance_withdrawals_read on customer_balance_withdrawals
  for select using (user_id = (select auth.uid()) or is_admin());

grant select on customer_balance_withdrawals to authenticated, service_role;

-- The one call the profile screen makes. Answers the request and the balance
-- after it, so the screen can redraw from the answer alone.
create or replace function request_balance_withdrawal(p_amount bigint, p_number text)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_number text := wallet_digits(p_number);
  v_balance bigint;
  v_id uuid;
  v_entry uuid;
begin
  if v_uid is null then
    raise exception 'sign in to ask for your money' using errcode = '42501';
  end if;
  if coalesce(p_amount, 0) <= 0 then
    raise exception 'a withdrawal has to be more than zero' using errcode = '22023';
  end if;
  -- an Egyptian mobile number: 11 digits, 010/011/012/015. The money goes to a
  -- wallet, so a landline or a half-typed number is refused here rather than
  -- discovered by Ali at the transfer screen.
  if v_number is null or v_number !~ '^01[0125][0-9]{8}$' then
    raise exception 'that is not a wallet number' using errcode = '22023';
  end if;

  v_balance := customer_balance_piasters(v_uid);
  if v_balance < p_amount then
    raise exception 'the balance does not cover that' using errcode = '22023';
  end if;

  insert into customer_balance_withdrawals
    (user_id, amount_piasters, destination, status)
  values (v_uid, p_amount, v_number, 'requested')
  returning id into v_id;

  -- the money leaves the balance now: a request he could still spend would be
  -- a request Ali pays twice
  insert into customer_balance_entries
    (user_id, amount_piasters, reason, source_kind, source_id, note)
  values (v_uid, -p_amount, 'withdrawal_requested', 'withdrawal', v_id, v_number)
  returning id into v_entry;

  update customer_balance_withdrawals set debit_entry_id = v_entry where id = v_id;

  return jsonb_build_object(
    'ok', true,
    'withdrawalId', v_id,
    'amountPiasters', p_amount,
    'destination', v_number,
    'requestedAt', now(),
    'balancePiasters', customer_balance_piasters(v_uid));
end $$;

revoke execute on function request_balance_withdrawal(bigint, text) from public, anon;
grant execute on function request_balance_withdrawal(bigint, text) to authenticated;

-- What the customer sees about his own requests: open first, then the history.
-- Named my_withdrawals, not withdrawals: a function that shares the table name
-- reads in a FROM clause as the table, and a name that means two things in one
-- schema is a bug waiting for the next reader.
create or replace function customer_balance_my_withdrawals(p_limit int default 20)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_limit int := least(greatest(coalesce(p_limit, 20), 1), 100);
begin
  if v_uid is null then
    raise exception 'sign in to read your withdrawals' using errcode = '42501';
  end if;
  return jsonb_build_object('rows', coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', w.id,
             'amountPiasters', w.amount_piasters,
             'destination', w.destination,
             'status', w.status,
             'requestedAt', w.requested_at,
             'sentAt', w.sent_at) order by w.requested_at desc)
      from (select * from customer_balance_withdrawals
             where user_id = v_uid
             order by requested_at desc limit v_limit) w), '[]'::jsonb));
end $$;

revoke execute on function customer_balance_my_withdrawals(int) from public, anon;
grant execute on function customer_balance_my_withdrawals(int) to authenticated;

-- The admin's list: who, how much, where to send it, and when he asked. Newest
-- request first, because the promise is a clock and the oldest is the one that
-- is closest to breaking it.
create or replace function admin_balance_withdrawals(p_limit int default 100, p_open_only boolean default true)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_limit int := least(greatest(coalesce(p_limit, 100), 1), 300);
  v_open boolean := coalesce(p_open_only, true);
  v_total bigint;
  v_rows jsonb;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  -- the count is of everything that matches, not of the page: a screen that says
  -- "dealt with: 100" when there are 340 is a screen that lies at the moment
  -- somebody is asking where their money went
  select count(*) into v_total
    from customer_balance_withdrawals w
   where not v_open or w.status = 'requested';

  -- Two orders on purpose. The waiting list is a deadline queue, so the oldest
  -- request is the most urgent. The record of what has been dealt with is read
  -- newest first, because the question it answers is "what happened to the
  -- payment I just made", and a limit with no offset would otherwise hide the
  -- newest rows for ever.
  with picked as (
    select w.*,
           case when v_open then w.requested_at end as k1,
           case when v_open then null::timestamptz else w.requested_at end as k2
      from customer_balance_withdrawals w
     where not v_open or w.status = 'requested'
     order by k1 asc nulls last, k2 desc nulls last
     limit v_limit
  )
  select coalesce(jsonb_agg(
           jsonb_build_object(
             'withdrawalId', p.id,
             'userId', p.user_id,
             'customerName', u.display_name,
             'customerPhone', u.phone,
             'amountPiasters', p.amount_piasters,
             'destination', p.destination,
             'method', p.method,
             'status', p.status,
             'requestedAt', p.requested_at,
             'sentAt', p.sent_at,
             'sentBy', p.sent_by,
             'note', p.note,
             -- hours since he asked: the 24 to 48 hour promise is the only
             -- number on this screen that can be broken silently
             'hoursWaiting', round(extract(epoch from (now() - p.requested_at)) / 3600.0, 1))
           order by p.k1 asc nulls last, p.k2 desc nulls last), '[]'::jsonb)
    into v_rows
    from picked p
    join users u on u.id = p.user_id;

  return jsonb_build_object('total', v_total, 'openOnly', v_open, 'rows', v_rows);
end $$;

revoke execute on function admin_balance_withdrawals(int, boolean) from public, anon;
grant execute on function admin_balance_withdrawals(int, boolean) to authenticated;

-- Mark it sent. Idempotent: a second click answers already, and nothing moves.
create or replace function admin_balance_withdrawal_sent(p_id uuid, p_note text default null)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  w customer_balance_withdrawals%rowtype;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  select * into w from customer_balance_withdrawals where id = p_id for update;
  if not found then
    raise exception 'withdrawal not found' using errcode = 'P0002';
  end if;
  if w.status = 'sent' then
    return jsonb_build_object('ok', true, 'already', true, 'sentAt', w.sent_at);
  end if;
  if w.status = 'cancelled' then
    raise exception 'this request was cancelled' using errcode = '22023';
  end if;

  update customer_balance_withdrawals
     set status = 'sent', sent_at = now(), sent_by = (select auth.uid()),
         note = nullif(btrim(coalesce(p_note, '')), '')
   where id = p_id;

  return jsonb_build_object('ok', true, 'withdrawalId', p_id);
end $$;

revoke execute on function admin_balance_withdrawal_sent(uuid, text) from public, anon;
grant execute on function admin_balance_withdrawal_sent(uuid, text) to authenticated;

-- The request that cannot be sent: a wrong number, a closed wallet. The money
-- goes back into the balance with its own credit row, and the request stays on
-- the record as cancelled with the reason. Cancelling is not a way to refuse a
-- small withdrawal; it is the repair for a request that could not arrive.
create or replace function admin_balance_withdrawal_cancel(p_id uuid, p_reason text)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  w customer_balance_withdrawals%rowtype;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if nullif(btrim(coalesce(p_reason, '')), '') is null then
    raise exception 'say why the request could not be sent' using errcode = '22023';
  end if;

  select * into w from customer_balance_withdrawals where id = p_id for update;
  if not found then
    raise exception 'withdrawal not found' using errcode = 'P0002';
  end if;
  if w.status = 'sent' then
    raise exception 'this request was already sent' using errcode = '22023';
  end if;
  if w.status = 'cancelled' then
    return jsonb_build_object('ok', true, 'already', true, 'cancelledAt', w.cancelled_at);
  end if;

  update customer_balance_withdrawals
     set status = 'cancelled', cancelled_at = now(), cancel_reason = btrim(p_reason)
   where id = p_id;

  insert into customer_balance_entries
    (user_id, amount_piasters, reason, source_kind, source_id, note)
  values (w.user_id, w.amount_piasters, 'withdrawal_cancelled', 'withdrawal', w.id,
          btrim(p_reason))
  on conflict (source_kind, source_id, reason) where source_id is not null do nothing;

  return jsonb_build_object('ok', true, 'withdrawalId', p_id,
                            'balancePiasters', customer_balance_piasters(w.user_id));
end $$;

revoke execute on function admin_balance_withdrawal_cancel(uuid, text) from public, anon;
grant execute on function admin_balance_withdrawal_cancel(uuid, text) to authenticated;
