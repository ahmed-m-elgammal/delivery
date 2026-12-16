# One rule, whoever acts

A design note on refusals, proof of delivery and settlement. It records the shape the code should take. It is not a rule and not a decision.

## Where this sits, and why

`docs/`, beside `docs/rules-v1.md` and `docs/decisions-log.md`, because it depends on both and replaces neither. `rules-v1.md` says what the business wants; `decisions-log.md` says what was settled and by whom; this note says how the code should be arranged so those two can be read once and applied everywhere. When this note and `rules-v1.md` disagree, `rules-v1.md` wins and the disagreement is written down in the last section rather than smoothed over.

Nothing here is being built today except the first part, and the first part is being built in this shape so it is not thrown away.

## The diagnosis

Three faults share one cause: **the app decides what is allowed by which screen you came through, not by what the order is allowed to become.**

- **Refusals are admin-only because the admin screen was written first.** A part's terminal states are `cancelled`, `rejected` and `delivered`, and the step table says who may set each: `cancelled` is `system` and `admin` (`supabase/migrations/0005_status.sql`), so a rider standing at a door with a refused bag has no outcome to record. The money side already exists and is already correct - `record_refusal_ledger` charges the fee once per part and is not callable by `authenticated` (`supabase/migrations/0021_promo_fixes.sql`) - but the only way to reach it is an admin action.
- **Delivery is a swipe because the swipe was the first version.** The rider's screen ends in one gesture that advances one step: `packages/rider/lib/src/presentation/rider_order_actions_bar.dart`, "the one step, taken by a swipe". A step table that knows who may set a step, and a screen that offers one gesture, means the app's shape decides the order's shape.
- **Settlement is all-time because the balance was the only number that existed.** `admin_settlement_accounts` sums every ledger entry for an account (`supabase/migrations/0059_admin_riders_and_settlements.sql`), so the number on the admin screen and the number on the rider's card are the same number only as long as nobody needs a period. The ledger entries already carry timestamps; nothing reads them as a period.

Each of the three sections below is an instance of that one cause, and each is fixed the same way: the rule moves to the state machine, and the screen becomes one caller of it among others.

## 1. Refusal

One order-part outcome function that every actor calls - rider, admin, vendor, system - carrying a reason code and recording the actor. The state machine decides which outcomes are legal from which state, and the money hook fires from there, once, whoever called.

What that changes:

- "Can a rider refuse" becomes a permission in the step table (`set_by_roles`), not a screen that does not exist. The same call serves the vendor refusing its own part and the system refusing on a timeout.
- The actor is recorded with the outcome, so the audit trail answers "who refused this" without inferring it from which screen wrote the row.
- The money hook has one caller, so a refusal can never charge twice or miss the charge because a different path was used. `record_refusal_ledger` is already idempotent per part; the point is to keep it that way while more actors reach it.
- The reason code is the same list the customer's copy is keyed on, so the message and the ledger entry cannot disagree.

**Open, and it belongs in a setting rather than in code:** who carries the cost when a customer refuses. The current written answer is customer-pays - `docs/rules-v1.md` section 7, rule 7.1, agreed from Ali's message 51980875 and detailed there per item type - and the ledger already behaves that way. Whether that stays the answer once refusal is a general outcome for every actor, and in particular who carries the cost when a *vendor* or a *rider* refuses a part, is a business decision Ali has been asked. It goes in a setting, not in a branch, and the question keeps its home in `docs/rules-v1.md` section 0 per the convention stated at the top of `docs/open-items.md`.

## 2. Proof of delivery

Do not choose code-or-photo as a one-off. Delivery evidence is a concept with methods - a code, a photo, a signature, or nothing - each with what it proves and what it stores:

- **A code** proves the person at the door knew the code. It stores no personal data.
- **A photo** proves something was left somewhere. It stores a picture of a place, and possibly a person, and possibly the inside of a home.
- **A signature** proves someone wrote something. It stores a handwriting sample.
- **Nothing** proves nothing, and is the honest default where nothing is required.

Once the methods exist as one concept, the platform can require a method per vendor type or per order value, and the launch choice becomes configuration rather than architecture. The step table already carries per-step behaviour (`notifies`, `is_terminal`, `kind`); evidence requirements belong in the same kind of configuration, not in a screen.

Evidence is stored by reference with a retention period, and that has to be right before a single photo is taken. A photo collected badly cannot be un-collected: it is a privacy problem with no undo. This is the reason the note exists before the feature rather than after it.

## 3. Settlement

Make the shift the accounting unit. Ledger entries already carry timestamps; give each entry a shift, and make settlement always "close this shift", carrying the balance forward.

Then:

- The rider's card and the admin screen show the same number by construction, because both read the open shift rather than "everything".
- Per-day reconciliation comes free, because a closed shift is a period with a total.
- The existing rules keep holding: entries are never edited, only corrected by a new entry (`docs/rules-v1.md` section 11, rule 11.3), and an admin settles both riders and vendors (rule 11.2).
- A rider with unsettled cash still cannot delete the account (rule 11.6), now with a period that says which cash.

## The principle

**The same rules whoever acts.** Four or five things are admin-only today because the admin screen came first, and each becomes a bug the day a rider or a vendor needs it. The fix is never a second screen; it is the rule moving into the place that decides, and every actor becoming a caller.

## Cost, as Ali put it

The patches are one to two days each. The durable versions are two to three times that. Refusal is the cheapest to do properly, because it is mostly consolidating two paths that already exist rather than inventing one.

## What is being done now

The refusal outcome itself is not built. What exists is one way out of a job that is not a refusal: a rider can hand an order back before pickup (`supabase/migrations/0155_rider_drop_order.sql`), which releases his bags, writes no status, no event and no money, and tells the customer nothing. A customer's refusal is still recorded by an admin (`supabase/migrations/0065_admin_record_refusal.sql`), and the rider app has no outcome to record at a door. So section 1 is still the shape to build, and nothing built so far forecloses it: the hand-back writes nothing an outcome function would have to undo.

Proof of delivery is not patched, and none of it exists. No code, no photo and no signature is collected at a door: the rider marks the order delivered and the app stores nothing else. A photo collected badly is a privacy problem that cannot be undone, so it waits for the shape above rather than shipping a method before the concept.

Settlement is half-built, in a different shape from section 3. A shift exists as the period (`supabase/migrations/0188_rider_shifts.sql`) and the money is read through one window function (`supabase/migrations/0187_rider_money_window.sql`), so a shift and the money tab cannot disagree about the same rows. But a ledger entry carries no shift, and settlement is still the all-time balance: `admin_settle` settles against the balance, not against a closed period. Giving each entry a shift is still the work.

## Contradictions and open points, left visible

- **The cancel rule exists twice.** The app re-derives the server's cancel condition for a part accepted at placement time, and the server starts from `order_parts.accepted_at`; the two had already drifted once and were brought back together in #664. Section 1 above removes the second copy by construction. Until then, any new outcome must be added in both places or it will drift again.
- **A refusal has no step of its own.** `delivery_platform` and `delivery_own_rider` have `cancelled` and `rejected` but no refusal outcome, so today a refusal rides a cancel. Section 1 adds the outcome; the customer-facing text keys for it do not exist yet.
- **The promo share on a refused part is decided and not built.** `docs/rules-v1.md` section 7, rule 7.6 (Q56, 9 Dec 2026): the promo follows the refused food, the customer pays the price agreed at checkout, the vendor is still paid in full and the platform carries the promo share. It is written down as not built, and section 1's single money hook is where it will have to live.
- **"No order status changes without a push notification"** is a rule in `AGENTS.md` rule 6, enforced by one trigger that is the only writer of a notifications row. Any new outcome added in section 1 is a status change and inherits that rule; it is listed here so nobody adds an outcome that moves an order and says nothing.
- **Who carries the cost when a customer refuses** is open as described in section 1, with the current written answer cited there rather than restated.
