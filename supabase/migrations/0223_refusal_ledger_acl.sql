-- 0223: the refusal money writer is not callable by the API roles.
--
-- 0213 replaced the two-argument record_refusal_ledger with the six-argument
-- one and never restated its ACL, so the only revoke in the tree (0021:143)
-- names the signature that no longer exists and the live function carries
-- PUBLIC execute. It is SECURITY DEFINER, so RLS is bypassed, and it is
-- reachable as POST /rest/v1/rpc/record_refusal_ledger: one call as anon writes
-- ledger rows with no decision behind them, and a part that already carries a
-- refusal row then makes the real refusal write nothing.
--
-- The hole predates this work. This migration is the ACL and nothing else: the
-- function is 0213's text, and no behaviour changes.

revoke execute on function record_refusal_ledger(uuid, uuid, text, text, text, uuid)
  from public;
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function record_refusal_ledger(uuid, uuid, text, text, text, uuid)
      from authenticated;
  end if;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function record_refusal_ledger(uuid, uuid, text, text, text, uuid)
      from anon;
  end if;
end $$;