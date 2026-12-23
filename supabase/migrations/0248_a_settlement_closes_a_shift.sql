-- 0248: a settlement names the shift it closes.
--
-- The hole: 0188 gave a shift its own figures (earned, collected, net) and said
-- the period is what the cash is handed over against, but nothing joined the
-- two. admin_settle (0059, audited in 0145) settles against money_balance, an
-- all-time sum, so the admin settles the whole account and the hand-in is tied
-- to no day. A rider who hands in Tuesday's cash leaves a row that could as
-- well be Monday's.
--
-- What this migration adds, in the order it reads:
--
--   settlements.shift_id      the shift the settlement closes. Nullable: a
--                             settle against the whole balance (a rider who
--                             owes from three shifts, an adjustment, a vendor
--                             payout) is still a settlement with no shift, and
--                             every row written before today keeps working.
--   settlements_one_per_shift one shift, one settlement, held by the database.
--                             A second tap is refused by the row that already
--                             exists, not by a screen remembering to disable a
--                             button, and the rider's "settled" line cannot be
--                             one of two settlements.
--   shift_money(shift)        one shift's figures, once. 0188 wrote the orders
--                             count and read the sums through
--                             rider_money_window (0187); a second reader of the
--                             same period would have had to copy both. The
--                             summary, the admin's list and the settle door all
--                             read this, so the figure the admin settles is the
--                             figure the rider was shown.
--   admin_settle_shift(shift) settles THAT shift: the amount is the shift's
--                             net, computed here, never sent from the screen.
--                             Positive net is cash handed in (0059's direction);
--                             negative is a payout to a rider the company owes
--                             (0103's direction, method included). One door,
--                             because which way a shift runs is arithmetic, not
--                             a choice the admin should have to make twice.
--   admin_settlement_accounts the rider rows carry the open shift and its
--                             figures, so the admin settles the shift he is
--                             looking at instead of the account behind it.
--   rider_shift_summary       the shift carries its settlement - id, time and
--                             amount - so a rider reads "settled" on the shift
--                             instead of hunting a hand-in row in the ledger.
--
-- Refusals stay P0001 'admin_money:<code>': no_shift, shift_open (a running
-- period's figures are still moving, so there is nothing final to settle),
-- shift_settled, nothing_to_settle, plus 0059's invalid_type, invalid_amount,
-- no_account, exceeds_balance and 0103's invalid_method, nothing_owed.
--
-- Cash only, integer piasters, and the ledger stays append-only: this writes
-- the same settlements row and negative-or-positive 'settlement' entry the two
-- existing doors write, and nothing else.

alter table settlements add column if not exists shift_id uuid references shifts (id);
comment on column settlements.shift_id is
  'The shift this settlement closes (0248), or null for a settle against the '
  'whole balance - a rider who owes from more than one period, an adjustment, '
  'a vendor payout.';

create unique index if not exists settlements_one_per_shift
  on settlements (shift_id) where shift_id is not null;

-- One shift's figures: the deliveries it finished and the money the ledger
-- wrote inside it. The one place the period's arithmetic is written - 0188's
-- orders count and 0187's window, together - so the rider's card, the admin's
-- list and the amount a settle records cannot disagree about the same day.
create or replace function shift_money(p_shift uuid)
returns table (orders bigint, collected bigint, earned bigint, net bigint)
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((select count(distinct e.order_id)
                     from ledger_entries e
                    where e.account_type = 'rider' and e.account_id = s.rider_id
                      and e.entry_type in ('cash_collected', 'rider_earning')
                      and e.order_id is not null
                      and e.created_at >= s.started_at
                      and (s.ended_at is null or e.created_at < s.ended_at)), 0)::bigint,
         w.collected, w.earned, w.net
    from shifts s
    cross join lateral rider_money_window(s.rider_id, s.started_at, s.ended_at) w
   where s.id = p_shift
$$;

comment on function shift_money(uuid) is
  'One shift''s deliveries and money (0188''s figures, 0187''s sums): the one '
  'place a period''s arithmetic is written, read by rider_shift_summary, '
  'admin_settlement_accounts and admin_settle_shift. No row for no shift.';

-- Settle one shift. The amount is the shift's own net, worked out here from the
-- ledger rows inside the period; the screen names a shift and a note, never a
-- figure. Positive net is the cash he hands in (0059); negative is money the
-- company owes him (0103), and only then does the method matter.
create or replace function admin_settle_shift(p_shift uuid, p_method text default 'cash', p_note text default null)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_shift shifts;
  v_fig record;
  v_bal bigint;
  v_id uuid;
  v_method text := coalesce(nullif(btrim(p_method), ''), 'cash');
begin
  perform money_require_admin();
  if p_shift is null then perform money_fail('no_shift'); end if;
  select * into v_shift from shifts s where s.id = p_shift;
  if v_shift.id is null then perform money_fail('no_shift'); end if;
  if not money_account_exists('rider', v_shift.rider_id) then perform money_fail('no_account'); end if;
  -- the same advisory key admin_settle and admin_payout take, so a hand-in, a
  -- payout and a shift settle on one account queue instead of all three
  -- passing a balance check on the same numbers
  perform pg_advisory_xact_lock(hashtextextended('rider:' || v_shift.rider_id::text, 0));
  -- a running period is not a finished one: its figures move with every
  -- delivery, so there is nothing final to settle until it closes
  if v_shift.ended_at is null then perform money_fail('shift_open'); end if;
  if exists (select 1 from settlements where shift_id = p_shift) then perform money_fail('shift_settled'); end if;
  select * into v_fig from shift_money(p_shift);
  if v_fig.net is null or v_fig.net = 0 then perform money_fail('nothing_to_settle'); end if;
  v_bal := money_balance('rider', v_shift.rider_id);
  if v_fig.net > 0 then
    if v_fig.net > v_bal then perform money_fail('exceeds_balance'); end if;
    insert into settlements (account_type, account_id, amount, settled_by, note, shift_id)
    values ('rider', v_shift.rider_id, v_fig.net, auth.uid(), nullif(btrim(p_note), ''), p_shift)
    returning id into v_id;
    insert into ledger_entries (account_type, account_id, entry_type, amount, settlement_id, note, created_by)
    values ('rider', v_shift.rider_id, 'settlement', -v_fig.net, v_id, nullif(btrim(p_note), ''), auth.uid());
  else
    if v_method not in ('cash', 'wallet') then perform money_fail('invalid_method'); end if;
    if v_bal >= 0 then perform money_fail('nothing_owed'); end if;
    if -v_fig.net > -v_bal then perform money_fail('exceeds_balance'); end if;
    insert into settlements (account_type, account_id, amount, method, settled_by, note, shift_id)
    values ('rider', v_shift.rider_id, v_fig.net, v_method, auth.uid(), nullif(btrim(p_note), ''), p_shift)
    returning id into v_id;
    insert into ledger_entries (account_type, account_id, entry_type, amount, settlement_id, note, created_by)
    values ('rider', v_shift.rider_id, 'settlement', -v_fig.net, v_id, nullif(btrim(p_note), ''), auth.uid());
  end if;
  -- 0145's rule: the money and its trail are one call. The shift is on the row,
  -- so the audit page can say which day the hand-in closed.
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (auth.uid(), 'admin_settle_shift', 'settlements', v_id::text,
          jsonb_build_object('account_type', 'rider', 'account_id', v_shift.rider_id,
                             'shift_id', p_shift, 'amount', abs(v_fig.net),
                             'direction', case when v_fig.net > 0 then 'in' else 'out' end));
  return jsonb_build_object(
    'settlement_id', v_id,
    'shift_id', p_shift,
    'account_id', v_shift.rider_id,
    'direction', case when v_fig.net > 0 then 'in' else 'out' end,
    'amount', abs(v_fig.net),
    'balance', money_balance('rider', v_shift.rider_id));
end $$;

comment on function admin_settle_shift(uuid, text, text) is
  'Settles one closed shift at the amount its own ledger rows come to (0248). '
  'The screen names the shift; the server decides the figure and the direction '
  'and records the shift on the settlement. Refused with shift_open while the '
  'period runs, shift_settled when it already has a settlement, and '
  'nothing_to_settle when the period came to zero.';

-- The admin's list, with the open shift on the row: the figures the settle
-- action is about, read from the same place the rider's card reads them. Only
-- riders with no vendor (0059: an own-rider vendor carries no money for Ali).
create or replace function admin_settlement_accounts(p_type text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform money_require_admin();
  if p_type = 'rider' then
    return coalesce((
      select jsonb_agg(jsonb_build_object(
        'account_id', r.user_id, 'name', jsonb_build_object('en', u.display_name, 'ar', u.display_name),
        'balance', coalesce(b.bal, 0), 'last_settled_at', s.at,
        'shift', case when sh.id is null then null else jsonb_build_object(
          'id', sh.id, 'started_at', sh.started_at, 'ended_at', sh.ended_at,
          'orders', coalesce(f.orders, 0), 'collected', coalesce(f.collected, 0),
          'earned', coalesce(f.earned, 0), 'net', coalesce(f.net, 0)) end)
        order by coalesce(b.bal, 0) desc, u.display_name)
      from riders r
      join users u on u.id = r.user_id
      left join (select account_id, sum(amount) bal from ledger_entries
                  where account_type = 'rider' group by account_id) b on b.account_id = r.user_id
      left join (select account_id, max(settled_at) at from settlements
                  where account_type = 'rider' group by account_id) s on s.account_id = r.user_id
      -- the shift waiting to be settled: the newest one that has closed and
      -- has no settlement yet. A running period is not offered, because its
      -- figures still move and admin_settle_shift refuses it (shift_open).
      left join lateral (select s2.id, s2.started_at, s2.ended_at from shifts s2
                          where s2.rider_id = r.user_id and s2.ended_at is not null
                            and not exists (select 1 from settlements st2 where st2.shift_id = s2.id)
                          order by s2.ended_at desc limit 1) sh on true
      left join lateral shift_money(sh.id) f on sh.id is not null
      where r.vendor_id is null), '[]'::jsonb);
  elsif p_type = 'vendor' then
    return coalesce((
      select jsonb_agg(jsonb_build_object(
        'account_id', v.id, 'name', v.name,
        'balance', coalesce(b.bal, 0), 'last_settled_at', s.at) order by coalesce(b.bal, 0) desc, v.slug)
      from vendors v
      left join (select account_id, sum(amount) bal from ledger_entries
                  where account_type = 'vendor' group by account_id) b on b.account_id = v.id
      left join (select account_id, max(settled_at) at from settlements
                  where account_type = 'vendor' group by account_id) s on s.account_id = v.id), '[]'::jsonb);
  end if;
  perform money_fail('invalid_type');
  return null;
end $$;

comment on function admin_settlement_accounts(text) is
  'Every rider (no vendor) or vendor with its balance and last settlement; a '
  'rider row also carries the shift waiting to be settled - the newest closed '
  'one with no settlement - and that shift''s figures (0248), so the screen '
  'settles the shift it is showing.';

-- The rider's own card: the same figures as before, plus the settlement that
-- closed the period, so "settled" is read on the shift and not looked for in
-- the ledger. Everything 0188 said about this payload still holds.
create or replace function rider_shift_summary(p_shift_id uuid default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := rider_uid();
  v_shift shifts;
  v_fig record;
  v_set settlements;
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
      'settlement_id', null, 'settled_at', null, 'settled_amount', null,
      'balance', (select w.balance from rider_money_window(v_uid, null, null) w));
  end if;

  select * into v_fig from shift_money(v_shift.id);
  -- one settlement per shift, so this is the settlement or nothing: a positive
  -- amount is cash he handed in, a negative one is money paid out to him
  select * into v_set from settlements st where st.shift_id = v_shift.id limit 1;
  return jsonb_build_object(
    'shift_id', v_shift.id,
    'started_at', v_shift.started_at,
    'ended_at', v_shift.ended_at,
    'is_open', v_shift.ended_at is null,
    'is_online', v_online,
    'has_rider_row', v_row,
    -- deliveries, counted off the same rows the money is summed from and with
    -- the same clock: one distinct order per order paid for inside the period
    'orders', v_fig.orders,
    'collected', v_fig.collected,
    'earned', v_fig.earned,
    'net', v_fig.net,
    'settlement_id', v_set.id,
    'settled_at', v_set.settled_at,
    'settled_amount', v_set.amount,
    -- what the whole account still owes, so the screen can print the balance
    -- the settlement walks back to zero without a second call
    'balance', (select w.balance from rider_money_window(v_uid, null, null) w));
end
$$;

comment on function rider_shift_summary(uuid) is
  'One of the caller''s shifts - the open one, the last closed one, or the id '
  'he names - with the orders it finished, the money the ledger wrote inside '
  'it, and the settlement that closed it (0248), plus his online flag and '
  'whether he has a riders row.';

-- clients call the settle door; the figures helper stays internal
revoke all on function shift_money(uuid) from public;
revoke all on function admin_settle_shift(uuid, text, text) from public;
do $$
declare f text;
begin
  foreach f in array array['shift_money(uuid)', 'admin_settle_shift(uuid, text, text)'] loop
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
      execute format('revoke all on function %s from authenticated', f);
    end if;
    if exists (select 1 from pg_roles where rolname = 'anon') then
      execute format('revoke all on function %s from anon', f);
    end if;
  end loop;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'grant execute on function admin_settle_shift(uuid, text, text) to authenticated';
  end if;
end $$;
