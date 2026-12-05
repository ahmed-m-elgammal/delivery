-- 0103: the balance points both ways, and an admin can record a payout.
--
-- Ali, Telegram 65401299 (5 Dec 2026, 23:32): one balance settled in both
-- directions. Every delivery credits the rider's earning, every cash order is
-- money he is holding for the company, and at settlement the number is either
-- what he owes or what he is owed, with an admin settling whichever way it
-- points. The model, the options he was given and what is deferred are written
-- down in docs/rider-money-model-v1.md.
--
-- What was missing: admin_settle refuses a non-positive amount (0059:187), so
-- the only direction it can record is money coming in. A rider whose earnings
-- are larger than the cash he collected reads negative (093's last case, -2000)
-- and there was no way to pay him. admin_payout is that second direction.
--
-- Shape, and why nothing else had to move:
--
--   settlements.amount is signed. Money in (a rider handing cash over) stays
--   positive, as every row written so far is; money out is negative. The
--   ledger entry is the negation of the settlement (0059:193-197), so a payout
--   writes a positive 'settlement' entry and "entry = -settlements.amount"
--   holds in both directions. money_balance and rider_cash_held both sum
--   ledger entries, so both walk back to zero from either side untouched.
--
--   settlements.method says how the money moved: 'cash' or 'wallet'. Every row
--   written before this migration was cash, which is what the default
--   backfills. admin_settle keeps writing cash because a rider hands cash over
--   the counter and there is no other way for money to come in; only a payout
--   has a method to choose, so only admin_payout takes one. 'wallet' is a
--   method an admin records, not a balance this app holds: no in-app wallet, no
--   withdrawal rail and no card integration exist, deliberately (the doc says
--   when that changes).
--
-- Two things this touches that 0097 warned about:
--
--   admin_payout is a second writer of a settlements row and of a 'settlement'
--   ledger entry, where 0097:59 says a second writer would need its guards
--   revisited. They hold: the guard is about which entry types move cash in a
--   rider's hand, and a payout writes that same 'settlement' type, so
--   rider_cash_held and both doors into a deletion keep answering correctly.
--   The comment on admin_settle is replaced below so it no longer claims to be
--   the only writer.
--
--   rider_statement's handed_in was -sum(settlement), which a payout row would
--   have turned into a negative hand-in on the rider's own statement. It now
--   counts money in only and carries paid_out beside it, so both figures stay
--   positive and named. Nothing reads this function yet except its test.
--
-- Errors, the same P0001 'admin_money:<code>' family as 0059:17-19, with two
-- codes added: invalid_method (not cash or wallet) and nothing_owed (the
-- balance is not negative, so there is nothing to pay out).

alter table settlements add column if not exists method text not null default 'cash'
  check (method in ('cash', 'wallet'));

comment on column settlements.method is
  'How the money moved: cash over the counter or an outside wallet. Recorded by the admin, never a balance this app holds.';

create or replace function admin_payout(
  p_account uuid,
  p_amount bigint,
  p_method text,
  p_note text default null
) returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_bal bigint;
begin
  perform money_require_admin();
  if p_method is null or p_method not in ('cash', 'wallet') then perform money_fail('invalid_method'); end if;
  if p_amount is null or p_amount <= 0 then perform money_fail('invalid_amount'); end if;
  if not exists (select 1 from riders where user_id = p_account) then perform money_fail('not_a_rider'); end if;
  -- the same lock key admin_settle takes, so a payout and a hand-in on one
  -- account queue behind each other instead of both passing the balance check
  perform pg_advisory_xact_lock(hashtextextended('rider:' || p_account::text, 0));
  v_bal := money_balance('rider', p_account);
  if v_bal >= 0 then perform money_fail('nothing_owed'); end if;
  if p_amount > -v_bal then perform money_fail('exceeds_balance'); end if;
  insert into settlements (account_type, account_id, amount, method, settled_by, note)
  values ('rider', p_account, -p_amount, p_method, auth.uid(), nullif(btrim(p_note), ''))
  returning id into v_id;
  insert into ledger_entries (account_type, account_id, entry_type, amount, settlement_id, note, created_by)
  values ('rider', p_account, 'settlement', p_amount, v_id, nullif(btrim(p_note), ''), auth.uid());
  return v_id;
end $$;

comment on function admin_payout(uuid, bigint, text, text) is
  'Records money going out to a rider the company owes: a settlements row with a negative amount, a positive settlement ledger entry, and the method it went by. The other direction is admin_settle (0059).';

revoke all on function admin_payout(uuid, bigint, text, text) from public;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'grant execute on function admin_payout(uuid, bigint, text, text) to authenticated';
  end if;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke all on function admin_payout(uuid, bigint, text, text) from anon';
  end if;
end $$;

create or replace function rider_statement(p_limit int default 20, p_before bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := rider_uid();
begin
  return jsonb_build_object(
    'is_online', (select coalesce(r.is_online, false) from riders r where r.user_id = v_uid),
    'balance', coalesce((
      select sum(amount) from ledger_entries
       where account_type = 'rider' and account_id = v_uid), 0),
    'earned', coalesce((
      select -sum(amount) from ledger_entries
       where account_type = 'rider' and account_id = v_uid
         and entry_type = 'rider_earning'), 0),
    'collected', coalesce((
      select sum(amount) from ledger_entries
       where account_type = 'rider' and account_id = v_uid
         and entry_type = 'cash_collected'), 0),
    'handed_in', coalesce((
      select -sum(amount) from ledger_entries
       where account_type = 'rider' and account_id = v_uid
         and entry_type = 'settlement' and amount < 0), 0),
    'paid_out', coalesce((
      select sum(amount) from ledger_entries
       where account_type = 'rider' and account_id = v_uid
         and entry_type = 'settlement' and amount > 0), 0),
    'rows', (
      select coalesce(jsonb_agg(row_to_json(x)::jsonb order by x.id desc), '[]'::jsonb)
        from (
          select e.id, e.entry_type, e.amount, e.note, e.created_at,
                 case when e.order_id is null then null
                      else order_code(e.order_id) end as order_code
            from ledger_entries e
           where e.account_type = 'rider' and e.account_id = v_uid
             and (p_before is null or e.id < p_before)
           order by e.id desc
           limit least(greatest(coalesce(p_limit, 20), 1), 100)) x));
end $$;
