-- 0145: the two money functions leave an audit row.
--
-- admin_settle (0059) and admin_payout (0103) move real money and wrote nothing
-- to audit_log, so the audit page read as complete while two of the actions an
-- admin can take with the most consequence were invisible in it.
--
-- Both rows are written inside the function that moves the money, in the same
-- transaction, after the balance check: a hand-in or a payout cannot land
-- without its audit row, and a refused call leaves none because nothing after
-- the refusal runs. Nothing else about either function changes - same
-- signature, same return, same errors - so the admin pages and the rider payout
-- flow do not notice this migration.

create or replace function admin_settle(p_type text, p_account uuid, p_amount bigint, p_note text default null)
returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_bal bigint;
begin
  perform money_require_admin();
  if p_type not in ('rider', 'vendor') then perform money_fail('invalid_type'); end if;
  if p_amount is null or p_amount <= 0 then perform money_fail('invalid_amount'); end if;
  if not money_account_exists(p_type, p_account) then perform money_fail('no_account'); end if;
  -- one settlement at a time per account, so two taps cannot both pass the balance check
  perform pg_advisory_xact_lock(hashtextextended(p_type || ':' || p_account::text, 0));
  v_bal := money_balance(p_type, p_account);
  if p_amount > v_bal then perform money_fail('exceeds_balance'); end if;
  insert into settlements (account_type, account_id, amount, settled_by, note)
  values (p_type, p_account, p_amount, auth.uid(), nullif(btrim(p_note), ''))
  returning id into v_id;
  insert into ledger_entries (account_type, account_id, entry_type, amount, settlement_id, note, created_by)
  values (p_type, p_account, 'settlement', -p_amount, v_id, nullif(btrim(p_note), ''), auth.uid());
  -- the audit row is written by the same call, after the balance check, so a
  -- hand-in cannot land money without it
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (auth.uid(), 'admin_settle', 'settlements', v_id::text,
          jsonb_build_object('account_type', p_type, 'account_id', p_account,
                             'amount', p_amount));
  return v_id;
end $$;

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
  -- same call, same transaction: a payout cannot land money without its row.
  -- The amount is the figure the admin paid out, positive: the action already
  -- says which way the money went, and a minus here would read as a clawback,
  -- which is the one thing an audit row must not be ambiguous about. The sign
  -- is in the settlements row and the ledger entry written above, where the
  -- arithmetic happens.
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (auth.uid(), 'admin_payout', 'settlements', v_id::text,
          jsonb_build_object('account_type', 'rider', 'account_id', p_account,
                             'amount', p_amount, 'method', p_method));
  return v_id;
end $$;
