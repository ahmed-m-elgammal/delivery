# Rider money: one balance, settled in both directions

Ali's decision (5 Dec 2026, Telegram 65401299): "ok good then do what is best
and make it in docs so we can back to it later". That authorises the change and
asks for this page. He did not name a model: the three options below were ours,
written in the words he was given them, and "do what is best" delegated the
pick. So the model on this page is the builder's pick under that authorisation,
correctable by him, not a model he chose. This page is the model as built, why
it is the one that was picked, and what is deliberately not built yet.

## The model

Every rider has one balance: the sum of his ledger entries. Three entry types
touch it, and nothing else does.

| Entry | Sign on his account | What it is |
| --- | --- | --- |
| `cash_collected` | + | the customer's cash he took at the door: the company's money in his hand |
| `rider_earning` | - | his cut of the delivery fee: his own money, so it cancels the cash he may keep |
| `settlement` | - in, + out | the row where the balance is walked back to zero |

So the balance is one number that can point either way:

- **positive**: he owes the company. He is holding more cash than his earnings.
- **negative**: the company owes him. His earnings are larger than the cash he
  collected.
- **zero**: square.

The admin settles whichever way it points. Two functions, one row type:

- `admin_settle` (0059) records money **in**: the rider hands cash over.
- `admin_payout` (0103) records money **out**: the company pays him, and the
  admin says how it went, `cash` or `wallet`.

Each settlement writes one `settlements` row and one `settlement` ledger entry,
the entry being the negation of the row. Both are append-only: a correction is
a new row, never an edit. A payout row carries a negative amount and a positive
ledger entry; a hand-in is the other way round. The method lives on the
`settlements` row, because it describes one payment, not the account.

The negative case is not only a card-era problem. It is reachable today: a
rider whose cut on an order is larger than the cash he collected reads negative
(that is the last case in `supabase/tests/093_cash_held_agrees.sql`). Before
0103 there was no way to pay him.

## The three options he was given

1. **One balance, settled both directions.** Every delivery credits his
   earning. Every cash order counts as money he is holding for us. At the end of
   the day the number is either what he owes us or what we owe him, and the
   admin settles whichever way it points. One screen, cash and card on the same
   day, nothing rebuilt when card goes live.
2. **Credit per order, he withdraws.** A card delivery lands in his in-app
   wallet the moment it is done and he withdraws when he wants. Best for trust,
   he watches each one land. Costs more: running a wallet with real balances and
   a withdrawal rail.
3. **Pay outside the app, mark it paid.** The app tracks what he is owed, you
   hand him cash or send it to his wallet, an admin marks it settled. Fastest to
   ship, weakest record, and a dispute becomes your word against his.

## Why 1, with 3 sitting under it

Option 1 was picked, and option 3 is how each payment is recorded inside it,
not a competing model.

- **One number, one concept.** Both directions are the same settlement row with
  a sign. Nothing in the ledger, the statement or the balance had to learn a
  second shape.
- **Card changes nothing underneath.** When card arrives the customer pays us
  and `cash_collected` stops being written, so every delivered order leaves a
  negative balance. The payout path already exists by then; only the payment
  rail is new.
- **Option 2 is a product of its own.** An in-app wallet means balances the app
  holds, a withdrawal rail, reconciliation and support for money that is ours
  until it is his. It waits until volume justifies running a wallet.
- **Option 3 on its own has no memory of what is owed.** "Pay outside and mark
  it paid" needs a balance to mark against; option 1 is that balance. So the
  marking sits under option 1: the admin pays outside the app (cash over the
  counter, or a transfer to his wallet) and records it with its method. The
  record is in the ledger rather than in a message thread.
- **The two directions stay apart in the data.** `rider_statement` carries
  `handed_in` and `paid_out` as two positive figures, so a payout never reads as
  a negative hand-in. The rider's Done screen reads that function and shows a
  payout as its own row, "The company paid you", never as a negative hand-in
  (`docs/rider-earnings.md`). The one thing still invisible is the method:
  `settlements.method` is on the row and on no screen.

## Deferred until card is live

Deliberately not built now, and not to be half-built by accident:

- **Card payments themselves.** v1 is cash on delivery only (AGENTS.md rule 6).
- **An in-app wallet.** No balances held by the app. `wallet` on a settlement
  row is a method the admin records, not an account we run.
- **A withdrawal rail.** No request-a-payout button, no transfers, no payout
  scheduling. The admin pays when he decides to.
- **Automatic settlement.** Nothing runs on a schedule; both directions are an
  admin action.

## Built with this model

- **The payout button on the settlements dashboard.** The screen (`web/src/features/admin-settlements/`) reads the sign of the
  balance, says **Pay** on a rider Marketak owes, asks how the money went (cash
  or wallet) and records it through `admin_payout`. A vendor balance below zero
  offers nothing, because no admin action can take money back from a vendor.
- **The rider's own account on the Done screen.** `packages/rider/` reads
  `rider_statement()` and shows the net balance over his ledger rows, paged
  back; a payout is one row among them. It was built after this page, against
  `docs/rider-earnings.md`, and changes nothing here: same function, same
  signed balance, two directions.

## Not built yet

- **Showing the method after the fact.** `settlements.method` is on the row and
  on no screen. The admin's account history lists the amount and the entry type,
  not how the money moved, and `rider_statement` returns no method, so the
  rider's Done screen shows the payout without saying cash or wallet.

## When card goes live

1. The customer's money arrives to us; `cash_collected` is no longer written.
2. Every delivered order leaves `rider_earning` alone on the account, so balances
   read negative and the amount owed is visible without new code.
3. `admin_payout` pays them out, in cash or to a wallet, with the method on the
   row.
4. Only then does option 2 become worth its cost: a wallet with per-order credit
   and withdrawals, sitting on a ledger that already carries the entries it
   needs.

## Where it lives

- `supabase/migrations/0059_admin_riders_and_settlements.sql` - `admin_settle`,
  the settlements table and the statement.
- `supabase/migrations/0097_rider_cash_held.sql` - the three entry types that
  move cash in a rider's hand.
- `supabase/migrations/0103_rider_payout.sql` - `admin_payout`,
  `settlements.method`, and the split of `handed_in` / `paid_out`.
- `supabase/migrations/0104_admin_settle_comment.sql` - the comment on
  `admin_settle`, which 0097 wrote when it was the only settlement writer.
- `web/src/features/admin-settlements/` - the screen: the Pay direction, the
  method choice, and the two new refusal lines.
- `packages/rider/` - the rider's side of the same statement: `rider_statement()`
  read and shown as the Done screen, built against `docs/rider-earnings.md`.
- `supabase/tests/053_admin_riders_settlements.sql`,
  `090_rider_online_and_statement.sql`, `093_cash_held_agrees.sql`,
  `0103_rider_payout.sql`.
