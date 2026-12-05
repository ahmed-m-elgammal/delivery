-- 0104: admin_settle's comment stops claiming to be the only settlement writer.
--
-- 0097:59-61 put this comment on admin_settle:
--
--   'The one path where cash is handed over: the only writer of a settlements
--    row and of a settlement ledger entry ... a second writer here would need
--    the guards in 0097 revisited.'
--
-- 0103 adds admin_payout, so the first half of that is no longer true. The
-- guards still hold, for the reason 0103 gives: a payout writes the same
-- 'settlement' entry type rider_cash_held sums, so both deletion doors keep
-- answering correctly.
--
-- Why the comment is here and not in 0103: 0103 was recorded on marketak-test
-- (the shared test project) while this PR was still open, and the applier
-- refuses a file whose sha256 changed after it was recorded. A recorded
-- migration is never edited, so the change gets its own number. 0103's header
-- says the comment "is replaced below"; this is where it is replaced.
--
-- A comment only. No behavior, no schema, no grants.

comment on function admin_settle(text, uuid, bigint, text) is
  'Records a settlement on a rider or a vendor account: a settlements row and its negated settlement ledger entry. On a rider it is money in, the cash he hands over (0059:187); on a vendor it is the food money paid out. 0103 adds admin_payout, the rider money-out direction. Any rule about cash in a rider''s hand reads the settlement entry type, so a third writer would need the guards in 0097 revisited.';
