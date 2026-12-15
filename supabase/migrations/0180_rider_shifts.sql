-- 0180: a rider's shift is written, and it is the period the money is settled
-- against.
--
-- The hole this closes: `shifts` exists (0007:22-30), admin_decide_rider closes
-- one (0059:127), and nothing else ever wrote it. riders.is_online was the only
-- sign that a rider was working (0090), so a day had no start and no end, and
-- the cash he collected had no period to settle against. The suite says it in
-- its own words: "rider supply stays null until the rider app writes shifts"
-- (063:294), and 0069 returns null for the same reason.
--
-- Spec 3.1, "Rider flow and dispatch": "Riders go online or offline and start
-- or end a shift. The cash ledger needs this." One act, two rows - so the flag
-- and the shift are written together, in one function and one transaction, and
-- neither can be true without the other:
--
--   set_rider_online(p_online)  keeps its signature, its answer and its
--                               refusals (0090) and now opens or closes the
--                               shift with the flag. Going online with a shift
--                               already running is a no-op, not a second row;
--                               going offline closes the one that is open.
--   rider_start_shift()         the named start. Refused with shift_open when
--                               one is already running: a rider who taps start
--                               twice is told, not handed two periods.
--   rider_end_shift()           the named end. Refused with active_part while a
--                               delivery is unfinished, the same refusal going
--                               offline has, and with no_open_shift when there
--                               is nothing to close.
--
-- Ending a shift is NOT refused while cash is unsettled, and that is a
-- decision rather than an omission. A rider's balance is settled at the counter
-- (0059 admin_settle) at a time Ali chooses, so refusing the end would leave a
-- rider who owes 200 at 23:00 unable to stop taking work - and, because the
-- dispatch board selects on riders.is_online (0053), still on the board and
-- still being offered deliveries. Cash is also the one thing the end cannot
-- fix: the period is what he hands over against, so it has to be able to close
-- first. The figures ride out on the summary instead - cash collected in the
-- shift and what the account still owes - so the rider sees what to hand in and
-- Ali settles against the period it came from. (If Ali ever wants the end
-- refused on a non-zero balance, it is one condition in rider_end_shift and the
-- same condition in set_rider_online's offline branch; it would also be a new
-- refusal on the toggle, which 0090 deliberately keeps to two.)
--
-- The figures are the ledger's, never a second arithmetic: rider_money_window
-- (0179) is the one place the sums are written, the money tab reads the whole
-- account through it, and a shift reads its own window through it.
--
-- Errors stay P0001 with 'rider:<code>': the four 0090 has, plus shift_open,
-- no_open_shift and no_shift.

-- One open shift per rider, held by the database rather than by a convention:
-- a second start cannot land even if two of them race past the advisory lock.
create unique index if not exists shifts_one_open_per_rider
  on shifts (rider_id) where ended_at is null;

-- The shift read asks for one rider's newest row.
create index if not exists shifts_rider_started_idx
  on shifts (rider_id, started_at desc);

-- At deploy: until now is_online was the only sign a rider was working, so a
-- rider can be online with no shift behind him. This model cannot describe
-- that state - and location writing (spec: only while online in a shift) would
-- inherit it - so every online rider is given the period he is already in,
-- once, here. Opening it rather than closing him is what keeps the build on
-- his phone working: the only online call that build has is
-- set_rider_online(true), which this migration refuses without a period, and
-- nothing on that build can open one. Idempotent: a rider whose shift is
-- already open is left exactly as he is, and the guard is the same one the
-- unique index holds.
insert into shifts (rider_id, started_at)
select r.user_id, now()
  from riders r
 where r.is_online
   and not exists (select 1 from shifts s
                    where s.id = r.current_shift_id and s.ended_at is null);
update riders r
   set current_shift_id = s.id
  from shifts s
 where s.rider_id = r.user_id
   and s.ended_at is null
   and r.is_online
   and r.current_shift_id is distinct from s.id;

-- A rider reads his own shifts and no longer writes one. Until now shifts_self
-- was `for all` (0023:116-119), so a client could insert or update a shift row
-- behind the flag and the two could disagree - the state this migration exists
-- to end. The row is written by the functions below, as the table's owner.
--
-- The predicate is 0023's, role check included: has_role('rider') is true only
-- for an approved rider, and dropping it would let a pending or revoked account
-- read its own shift rows (013 asserts the opposite). The admin's own read
-- policy (shifts_admin_read, 0023:120) is untouched, so this one needs no
-- is_admin() of its own.
drop policy if exists shifts_self on shifts;
create policy shifts_self_read on shifts for select
  using (rider_id = (select auth.uid()) and has_role('rider'));

-- The caller's open shift, or null. Internal: a shift id is never the client's
-- to name when it starts or ends one.
create or replace function rider_open_shift_id(p_rider uuid) returns uuid
language sql stable security definer set search_path = public, pg_temp as $$
  select s.id from shifts s
   where s.rider_id = p_rider and s.ended_at is null
   order by s.started_at desc
   limit 1
$$;

-- One shift, with its figures, and the two facts the presence bar needs to
-- decide what it is looking at: whether the rider is online, and whether he has
-- a riders row at all. One payload for one control, so the bar can never read a
-- flag and a shift from two calls that straddle a write.
--
-- With no id: the open shift, or the last one that closed - the one a rider
-- reads when he has just stopped, and the one Ali settles against. A rider who
-- has never had a shift gets a payload with no shift_id and zeroes rather than
-- null: "no shift yet" is an answer, not a failed read, and the bar draws it as
-- "Not on shift".
create or replace function rider_shift_summary(p_shift_id uuid default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := rider_uid();
  v_shift shifts;
  v_sum record;
  v_online boolean;
  v_row boolean;
begin
  select coalesce(r.is_online, false), true into v_online, v_row
    from riders r where r.user_id = v_uid;
  v_row := coalesce(v_row, false);
  v_online := coalesce(v_online, false);

  if p_shift_id is null then
    select * into v_shift from shifts s
     where s.rider_id = v_uid
     order by (s.ended_at is null) desc, s.started_at desc
     limit 1;
  else
    select * into v_shift from shifts s
     where s.id = p_shift_id and s.rider_id = v_uid;
    -- an id that is not the caller's is not an empty answer, it is a question
    -- about somebody else's day
    if v_shift.id is null then
      raise exception using errcode = 'P0001', message = 'rider:no_shift';
    end if;
  end if;

  if v_shift.id is null then
    return jsonb_build_object(
      'shift_id', null, 'started_at', null, 'ended_at', null,
      'is_open', false, 'is_online', v_online, 'has_rider_row', v_row,
      'orders', 0, 'collected', 0, 'earned', 0, 'net', 0,
      'balance', (select w.balance from rider_money_window(v_uid, null, null) w));
  end if;

  select * into v_sum from rider_money_window(v_uid, v_shift.started_at, v_shift.ended_at);
  return jsonb_build_object(
    'shift_id', v_shift.id,
    'started_at', v_shift.started_at,
    'ended_at', v_shift.ended_at,
    'is_open', v_shift.ended_at is null,
    'is_online', v_online,
    'has_rider_row', v_row,
    -- deliveries, counted off the same rows the money is summed from and with
    -- the same clock: one distinct order per order paid for inside the period.
    -- Counting order_events.at instead put the two on different clocks (the
    -- ledger row's created_at is its own moment, and a delivery's earning can
    -- land minutes after the event), so one order could be counted in one shift
    -- and paid in the next. A cancelled or refused order writes neither of these
    -- entry types, so it is not a delivery here.
    'orders', (select count(distinct e.order_id)
                 from ledger_entries e
                where e.account_type = 'rider' and e.account_id = v_uid
                  and e.entry_type in ('cash_collected', 'rider_earning')
                  and e.order_id is not null
                  and e.created_at >= v_shift.started_at
                  and (v_shift.ended_at is null or e.created_at < v_shift.ended_at)),
    'collected', v_sum.collected,
    'earned', v_sum.earned,
    'net', v_sum.net,
    -- what the whole account still owes, so the screen can print the balance
    -- the settlement walks back to zero without a second call
    'balance', (select w.balance from rider_money_window(v_uid, null, null) w));
end
$$;

comment on function rider_shift_summary(uuid) is
  'One of the caller''s shifts - the open one, the last closed one, or the id '
  'he names - with the orders it finished and the money the ledger wrote inside '
  'it, plus his online flag and whether he has a riders row. A rider with no '
  'shift gets a payload with no shift_id and zeroes.';

create or replace function rider_start_shift() returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := rider_uid();
  v_shift uuid;
begin
  -- one start at a time per rider: two taps queue here instead of both passing
  -- the "is one open" check
  perform pg_advisory_xact_lock(hashtextextended('rider_shift:' || v_uid::text, 0));
  v_shift := rider_open_shift_id(v_uid);
  if v_shift is not null then
    raise exception using errcode = 'P0001', message = 'rider:shift_open';
  end if;
  insert into shifts (rider_id) values (v_uid) returning id into v_shift;
  update riders set is_online = true, current_shift_id = v_shift where user_id = v_uid;
  if not found then
    raise exception using errcode = 'P0001', message = 'rider:no_rider_row';
  end if;
  return rider_shift_summary(v_shift);
end $$;

comment on function rider_start_shift() is
  'Opens the caller''s shift and puts him online in one transaction. Refused '
  'with shift_open when one is already running, and no_rider_row when the '
  'account has no riders row. Returns the new shift''s summary.';

create or replace function rider_end_shift() returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := rider_uid();
  v_shift uuid;
begin
  perform pg_advisory_xact_lock(hashtextextended('rider_shift:' || v_uid::text, 0));
  -- the same refusal going offline has, checked first and in the same order
  if rider_has_active_part(v_uid) then
    raise exception using errcode = 'P0001', message = 'rider:active_part';
  end if;
  v_shift := rider_open_shift_id(v_uid);
  if v_shift is null then
    raise exception using errcode = 'P0001', message = 'rider:no_open_shift';
  end if;
  update shifts set ended_at = now() where id = v_shift;
  update riders set is_online = false, current_shift_id = null where user_id = v_uid;
  if not found then
    raise exception using errcode = 'P0001', message = 'rider:no_rider_row';
  end if;
  return rider_shift_summary(v_shift);
end $$;

comment on function rider_end_shift() is
  'Closes the caller''s open shift and takes him offline in one transaction. '
  'Refused with active_part while a delivery is unfinished, and no_open_shift '
  'when nothing is running. Cash is not a refusal (0180). Returns the closed '
  'shift''s summary, which is what he hands cash in against.';

-- The toggle: the other switch, and only the other switch (docs/schema-v1.md:90,
-- AGREED: the shift switch is separate from the online switch). It keeps its
-- signature, its answer and its refusals, and it no longer opens or closes a
-- period: going offline is a break inside the day, not the end of it, and a
-- break must not split one day into two settlement periods.
--
-- What it gains is the other half of the invariant: the flag cannot be on with
-- no period to be on in. Going online with no open shift is refused with
-- no_open_shift, so the two facts cannot diverge from either side.
create or replace function set_rider_online(p_online boolean) returns boolean
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := rider_uid();
begin
  perform pg_advisory_xact_lock(hashtextextended('rider_shift:' || v_uid::text, 0));
  if p_online then
    -- 0090's first refusal stays first: a user with no riders row is told that,
    -- not that he has no period to be online in
    if not exists (select 1 from riders where user_id = v_uid) then
      raise exception using errcode = 'P0001', message = 'rider:no_rider_row';
    end if;
    if rider_open_shift_id(v_uid) is null then
      raise exception using errcode = 'P0001', message = 'rider:no_open_shift';
    end if;
  elsif rider_has_active_part(v_uid) then
    -- 0090's refusal, in 0090's order: an unfinished part is the reason he
    -- cannot stop, and it is checked before anything is written
    raise exception using errcode = 'P0001', message = 'rider:active_part';
  end if;
  update riders set is_online = p_online where user_id = v_uid;
  if not found then
    raise exception using errcode = 'P0001', message = 'rider:no_rider_row';
  end if;
  return p_online;
end $$;

comment on function set_rider_online(boolean) is
  'The rider''s own online flag (0090): whether work is coming to him now. It '
  'never opens or closes a shift (0180) - going offline is a break inside the '
  'day - and it is refused when there is no open shift to be online in. '
  'Refusals: not_signed_in, not_a_rider, no_rider_row, no_open_shift, active_part.';

-- admin_decide_rider closes a shift (0059:127) without the lock the rider's own
-- three doors take, so a revoke racing a start could commit a revoked rider
-- online with an open shift. Same function, one lock.
create or replace function admin_decide_rider(p_user uuid, p_decision text) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform money_require_admin();
  if p_decision not in ('approve', 'reject', 'revoke') then perform money_fail('invalid_decision'); end if;
  if not exists (select 1 from user_roles where user_id = p_user and role = 'rider') then
    perform money_fail('not_a_rider');
  end if;
  if p_decision = 'approve' then
    perform money_make_rider(p_user, null);
    return;
  end if;
  -- the same key a start, an end and the toggle take, so a revoke cannot land
  -- between a start's insert and its flag write
  perform pg_advisory_xact_lock(hashtextextended('rider_shift:' || p_user::text, 0));
  update user_roles
     set status = case p_decision when 'reject' then 'rejected' else 'revoked' end,
         decided_by = auth.uid(), decided_at = now()
   where user_id = p_user and role = 'rider';
  -- driver mode goes off at once: no shift, not online
  update riders set is_online = false, current_shift_id = null where user_id = p_user;
  update shifts set ended_at = now() where rider_id = p_user and ended_at is null;
end $$;

-- clients call the three doors and the read; the helpers stay internal
do $$
declare f text;
begin
  foreach f in array array['rider_open_shift_id(uuid)'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
      execute format('revoke all on function %s from authenticated', f);
    end if;
    if exists (select 1 from pg_roles where rolname = 'anon') then
      execute format('revoke all on function %s from anon', f);
    end if;
  end loop;
  foreach f in array array[
    'rider_start_shift()', 'rider_end_shift()', 'rider_shift_summary(uuid)'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
      execute format('grant execute on function %s to authenticated', f);
    end if;
    if exists (select 1 from pg_roles where rolname = 'anon') then
      execute format('revoke all on function %s from anon', f);
    end if;
  end loop;
end $$;
