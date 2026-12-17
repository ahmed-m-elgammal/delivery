-- 0226: order_fee_ledgered is server-side only.
--
-- 0024 created it and never revoked anything, so PUBLIC holds execute and
-- PostgREST exposes it as POST /rest/v1/rpc/order_fee_ledgered: anon and
-- authenticated can ask whether a given order carries its delivery fee. The
-- answer is one boolean about an order id the caller has to know already, so this
-- is a small leak rather than an open door - but it is the same shape as the
-- record_refusal_ledger hole 0223 closed, and a small leak on a money-adjacent
-- function is how the bigger ones get found.
--
-- Checked before revoking, because a revoke that breaks a caller path is worse
-- than the leak:
--
--   * nothing client-side calls it. No Dart, TypeScript or mjs file in the tree
--     names it, and no .rpc( call in the app or the dashboards does.
--   * every caller is server-side and runs as the owner when it calls this:
--     rider_card_json (0084, 0101, 0154, 0157, 0161) and rider_pool_card_json
--     (0109, 0121, 0131) are SECURITY DEFINER, record_refusal_ledger is SECURITY
--     DEFINER as 0213 left it, and order_events_write_ledger (0060), which is
--     what calls record_delivery_ledger, is SECURITY DEFINER too.
--     record_delivery_ledger itself is SECURITY INVOKER, and it is owner-only
--     (0021:142 revokes it from public, anon and authenticated), so the only way
--     to reach it is through that definer trigger.
--
-- A SECURITY DEFINER function calling this one executes as the owner, so its
-- answer is unchanged for every caller. The suite proves it rather than the
-- argument: 0101_rider_card_cash, 0109_rider_claim_pool_edges, 014_ledger_fee_once,
-- 010_ledger_fixes and 0105_rider_split_from_settings all run as the signed-in
-- rider and pass, and 226 calls rider_card_json as the rider and watches the
-- figure move by exactly the fee.
--
-- Undo: grant execute on function order_fee_ledgered(uuid) to public; which is
-- exactly where 0024 left it. (Granting it to anon and authenticated instead
-- leaves PUBLIC without it, which is the narrower state.) Reverting re-opens the
-- hole: the RPC is exposed again at POST /rest/v1/rpc/order_fee_ledgered for both
-- client roles. 226 will then fail on "anon cannot execute order_fee_ledgered",
-- and that red is the revert working, not a new fault.

revoke execute on function order_fee_ledgered(uuid) from public;
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function order_fee_ledgered(uuid) from authenticated;
  end if;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function order_fee_ledgered(uuid) from anon;
  end if;
end $$;
