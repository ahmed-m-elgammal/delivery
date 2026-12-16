-- 0218: a reversal may sit beside the row it reverses, and anon reads nothing.
--
-- 0020:12-23 makes the ledger's forward charges unique per part, per order and
-- per account: one cash_collected, one rider_earning, one vendor_food_due, one
-- platform_fee, one refusal_fee per order. Those indexes were written when every
-- row was a charge, and they do their job - a double charge still cannot land.
--
-- What they did not anticipate is the correction AGENTS.md asks for: the ledger
-- is append-only, so an admin override (0216) and a theft finding (0214) write a
-- NEW row whose amount is the negation of the row it undoes, with
-- reverses_entry_id pointing at it. That row has the same order, the same part,
-- the same entry type and the same account as the one it reverses, so every one
-- of those indexes rejects it: the override fails with a duplicate key on
-- refusal_fee, and theft fails on cash_collected, and neither reaches the app as
-- a P0001 it can read.
--
-- The fix is to constrain the forward charges only. A row that reverses another
-- row is not a second charge, it is the record that the first one was undone, so
-- it is excluded from the uniqueness. Everything the indexes protected still
-- holds, and the test in 213 proves it: two forward refusal fees on one order
-- still fail, and two forward food-due rows on one part still fail.

drop index if exists ledger_entries_once_per_part;
create unique index ledger_entries_once_per_part
  on ledger_entries (part_id, entry_type, account_type)
  where part_id is not null
    and reverses_entry_id is null
    and entry_type in ('cash_collected', 'rider_earning', 'vendor_food_due',
                       'refusal_food_due', 'platform_fee');

drop index if exists ledger_entries_fee_once_per_order;
create unique index ledger_entries_fee_once_per_order
  on ledger_entries (order_id)
  where entry_type = 'platform_fee' and part_id is null
    and reverses_entry_id is null;

drop index if exists ledger_entries_refusal_fee_once_per_order;
create unique index ledger_entries_refusal_fee_once_per_order
  on ledger_entries (order_id)
  where entry_type = 'refusal_fee'
    and reverses_entry_id is null;

comment on index ledger_entries_once_per_part is
  'One forward charge per part, entry type and account. A reversal (reverses_entry_id is not null) is the record that a charge was undone, not a second charge, so it is outside the constraint (0218).';
comment on index ledger_entries_refusal_fee_once_per_order is
  'One forward refusal fee per order. Reversals are outside the constraint (0218).';

-- The anon select 007z requires, and the grant that says so.
--
-- 007z requires anon select on every table in public, so the three new tables
-- get it and RLS is what keeps them empty: no policy admits anon to
-- part_outcomes, and both lookup policies require a signed-in session. The
-- exposure is nil because of the policy, not because of the grant - do not read
-- the grant as a decision to expose anything.
grant select on table part_outcomes to anon;
grant select on table refusal_reasons to anon;
grant select on table refusal_payers to anon;
