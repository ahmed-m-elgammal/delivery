# Rider earnings (Wave 2, approved)

Status: **approved, build against this.** This is the earnings section of the rider plan, written down as its own file so it can be found by that name. The content is the spec Main accepted on Dec 5; it is not a new proposal. It circulated earlier as `rider-wave2-done-spec.md` (sent to Main 12:37:57) and that file is the same spec. The screen is called **"Done"** in the app because that is where a rider lands to look at his money; the earnings content lives here.

## 0. What the plan says a rider's earnings should show

- **One screen, one tap from the Orders screen.** The Orders screen has two big tabs at the top: «طلبات دلوقتي» / "Now" (the existing list) and «اللي خلّصتها» / "Done" (this screen). There is no separate Earnings screen, no Earnings tab, and no bottom bar. Main's decision, 12:35: "Earnings on the Done screen's header instead of its own screen. One tap deep, no extra entry point."
- **Data:** `rider_statement(p_limit, p_before)` — already on main, in `0090_rider_online_and_statement.sql`. No backend work for this screen.
- **What it shows:** the net position (`balance`) as a header, and the ledger rows under it, paged. Nothing else.
- **What it does not show, and why** (see §8 and §9): no earnings total, no weekly figure, no daily totals, no cash-in-hand figure, no chips, no "what you're owed".

## Rules R1–R8 (from the Wave 1 spec, apply to every rider screen)

- R1 one primary action per screen, 56px+, filled.
- R2 icon + word on every row, button, chip, state.
- R3 numbers loudest (32px+ bold, label 14px under).
- R4 short spoken Egyptian, no jargon.
- R5 one tap deep.
- R6 body 18, row title 18 bold, label 14 min, targets 56px, design at text scale 1.3.
- R7 colour never alone (icon + word in every coloured state; check greyscale).
- R8 one accent, two weights, flat cards with a mid-grey 1px border (not black), 16px side padding.
- Colour rule: the accent (crimson) is for the one action and for errors only. ON states use green + the word.

No cash total, no earnings total, no weekly figure, no filter chips. Only `balance` and `rows` are shown. Nothing here reads `cashPiasters`. The words "cash", "holding", "in your hand", "earned", "paid" never appear on this screen.

---

## 1. Entry

Orders screen has two big tabs at the top: «طلبات دلوقتي» / "Now" (existing list) and «اللي خلّصتها» / "Done" (this screen). One tap.

## 2. Header: net position (`balance`)

- Label (14): «حسابك مع الشركة» / "Your account with the company", with a scale/ledger icon.
- The number: 40 bold with «جنيه» / "EGP" small beside it. Latin digits, LTR-isolated, amount formatted with `egpFromPiasters` / `AppNumberFormat` (builder confirms the ledger unit is piasters).
- A sentence under the number states the sign in words (colour never alone, each with icon):
  - Positive: ⬆ «عليك للشركة» / "You owe the company".
  - Negative: ⬇ «الشركة عليها ليك» / "The company owes you". Show the absolute value, never a bare minus.
  - Zero: ✔ «حسابك متساوي» / "You're square", with «مفيش عليك ولا ليك حاجة» / "Nothing owed either way".
- Caption, always (14, grey): «اللي حصّلته ناقص اللي سلّمته واللي اتحسب ليك» / "What you collected, minus what you handed in and what was credited to you." This tells the rider it is a net and not what is in his hand.
- Negative case, one extra line, only when Call support is configured: «لو عايز تسوّي حسابك كلّم الدعم» / "To settle your account, call support", with a call action. Do not say or imply that it will be paid. Known gap: the settle path cannot currently settle a rider who is owed money, so the screen must not promise it.
- No button on the header. Colour: neutral for all three states. Green only for the zero tick. No red/crimson (accent is for errors).

## 3. Rows (the list under the header)

- Grouped by day: a day header with the date only. No per-day totals, no delivery counts (no sums are available).
- Each row (64px+, icon + sentence + amount + time):
  - `cash_collected`: 💵 «اتحصّل من الزبون» / "Collected from the customer". Amount shown as a plain number. Tag: ⬆ «بيزوّد اللي عليك» / "Adds to what you owe".
  - `settlement`: ✔ «سلّمت» / "You handed in". Tag: ⬇ «بيقلّل اللي عليك» / "Reduces what you owe".
  - `rider_earning`: 🧾 «اتحسب ليك» / "Credited to you". Tag: ⬇ «بيقلّل اللي عليك». No word "earned", no "paid", no implication of payment.
    - **No payment subline on this row, and the reason matters:** statement rows carry no `settlement_id` and no payment method, so a per-row "not paid" would be a claim the data cannot support in either direction. A row can say what was credited; it cannot say whether that credit has been paid out. «مش معناها اتدفع» belongs to the aggregate `earned` figure (which does not ship), never to a row.
  - Any other entry type (adjustment, refusal correction, anything new): neutral «حركة تانية» / "Other entry" with the amount and the tag for its sign. Never hidden and never labelled as one of the three above. A new type must not silently show as the wrong sentence. Add a test with an unknown type.
- Row second line (14): time, and the order code (LTR-isolated) when the row has a part reference. If the row has no part reference, omit the code.
- Amount shown as an absolute number; the tag carries the direction, so the rider never reads a minus sign. The tag has icon + words.
- Not tappable, no chevron. (The read-only order screen from PR 3 can make rows with a part reference tappable later. Not in this wave.)

## 4. Paging

Load 30 rows with `p_limit`; "Load older" at the bottom as a full-width outlined button «شوف أقدم» / "See older", calling with `p_before` from the last row's key. Never fetch all rows. The header (`balance`) always shows the all-time figure and does not change as pages load.

## 5. States

- Loading: skeleton for header and rows.
- Empty (no rows): header at zero, plus 🛵 «لسه مفيش حركات» / "No entries yet".
- Failed refresh over existing data: the stale banner the list already uses.
- Error with no data: 📡 «مقدرناش نحمّل. حاول تاني» / "Couldn't load. Try again", one 56px primary button «حاول تاني».
- Header failure with rows loaded, or the reverse: each part fails on its own with its own retry, never a blank screen.

## 6. RTL and layout

Amount, order code, phone and dates isolated LTR where mixed with Arabic. Large number must shrink, not clip, for 6-digit amounts at text scale 1.3. Targets 56px. One accent colour. Mid-grey 1px borders.

## 7. Acceptance

Frames EN and AR at 1.0 and 1.3: header positive, negative, zero; negative with and without the support line; rows of every type including "other"; day headers; empty; stale banner; error; See older. Greyscale pass of the three header states and the tag icons.

Tests: header number equals `balance`; sign words match sign; none of the forbidden words appear in any string on this screen (grep test over the screen's strings); unknown entry type renders neutral; paging uses the keyset and never refetches page 1; amounts format from piasters (confirm unit); no control without icon + word.

## 8. Do not ship

No cash figure, no "what you're owed", no weekly or daily totals, no chips, no limit bar, no promise of payment. When `admin_settle` is fixed and a window argument exists, a cash figure and a weekly figure become possible and are a separate decision.

---

## 9. Copy, both languages

| Where | Arabic | English | Suggested key |
| --- | --- | --- | --- |
| Tab 1 | طلبات دلوقتي | Now | `rider_done_tab_now` |
| Tab 2 | اللي خلّصتها | Done | `rider_done_tab_done` |
| Header label | حسابك مع الشركة | Your account with the company | `rider_done_net_label` |
| Unit | جنيه | EGP | `rider_done_currency` |
| Sign, positive | عليك للشركة | You owe the company | `rider_done_sign_owe` |
| Sign, negative | الشركة عليها ليك | The company owes you | `rider_done_sign_owed` |
| Sign, zero | حسابك متساوي | You're square | `rider_done_sign_zero` |
| Zero subline | مفيش عليك ولا ليك حاجة | Nothing owed either way | `rider_done_sign_zero_sub` |
| Header caption | اللي حصّلته ناقص اللي سلّمته واللي اتحسب ليك | What you collected, minus what you handed in and what was credited to you | `rider_done_net_caption` |
| Negative + support | لو عايز تسوّي حسابك كلّم الدعم | To settle your account, call support | `rider_done_net_support` |
| Row: collected | اتحصّل من الزبون | Collected from the customer | `rider_done_row_collected` |
| Row: handed in | سلّمت | You handed in | `rider_done_row_settlement` |
| Row: credited | اتحسب ليك | Credited to you | `rider_done_row_earning` |
| Row: other | حركة تانية | Other entry | `rider_done_row_other` |
| Tag: up | بيزوّد اللي عليك | Adds to what you owe | `rider_done_tag_up` |
| Tag: down | بيقلّل اللي عليك | Reduces what you owe | `rider_done_tag_down` |
| Paging | شوف أقدم | See older | `rider_done_older` |
| Empty | لسه مفيش حركات | No entries yet | `rider_done_empty` |
| Error | مقدرناش نحمّل. حاول تاني | Couldn't load. Try again | `rider_done_error` |
| Retry | حاول تاني | Try again | `rider_done_retry` |

Strings go in `rider_ar.arb` with the English counterpart and the generated files in the same commit.

## 10. Decisions behind this screen (so nobody rebuilds a cut version)

The figures on this screen changed twice in one hour on Dec 5. Both earlier versions were cut. Build only what is above.

1. **12:35** — plan proposed two header figures: cash in hand and this week's earnings. Main approved earnings living on the Done header. Cut.
2. **12:36:02** — Main cut it to one figure, `collected − handed_in`, labelled as that subtraction. Cut.
3. **12:37:13** — no derived cash total ships. `admin_settle` guards `p_amount > v_bal` against the signed net including earnings, so a rider who collected 200 and earned 150 can have a handover of at most 50 recorded; `handed_in` becomes 50 while he handed over 200 and `collected − handed_in` then reads 150 while he is holding nothing. Also: all four statement figures are all-time with no window (only `rows` is paged), and `cash_collected` is only ever written positive at delivery, so a part delivered then refused leaves its cash in the sum while the correction lands in an entry type `collected` does not read. The guard is filed as its own bug.
4. **12:36:59** — the `earned` aggregate does not ship as a figure: "leave it out." `rider_earning` still appears as a ledger row, because the statement returns it as a row. The "not paid" subline Main discussed with that figure stays with the figure, not the row: rows return no `settlement_id` and no method, so a row-level payment claim would be unsupported either way. Do not move it down onto the row.

The result is the header plus rows above: the only figure on the screen is `balance`, and it is called a net position, never cash.

## 11. Build notes (6 Dec 2026)

The build follows this file with the rulings below, all from Main on 6 Dec after
the reviewer and the tester read it against 2c54feed.

1. Section 3's settlement row splits on the sign of `rows.amount`, not on the
   entry type: negative stays «سلّمت» / "You handed in" with the tag it has,
   positive becomes «استلمت من الشركة» / "The company paid you" with «بيقلل اللي
   الشركة عليها ليك» / "Reduces what the company owes you". Before the split a
   payout of 150 read as a hand-in of 150, which is a false statement about
   money.
2. "paid" is exempt from section 7's forbidden-word list on the payout row only,
   for the reason above. Every other string on the tab still passes the list,
   and `test/rider_done_view_test.dart` holds it.
3. Section 3's "when the row has a part reference" cannot be tested: `rows`
   carries no `part_id`. The only test available is `order_code != null`, which
   is exactly when `order_id` is not null (0103:145-152).
4. Section 5's two independent error states cannot happen: `balance` and `rows`
   come from one call. There is one first-load error and one stale-over-data
   banner.
5. Day grouping uses the phone's calendar day. The app carries no time zone
   database and the tech stack allows no new package without Ali, so pinning
   Africa/Cairo by hand would be a fixed offset that is an hour wrong through
   Egypt's daylight saving, at exactly the hour a delivery lands. A rider in
   Egypt on an Egyptian phone gets the Cairo day from the OS. The clean fix is
   the server sending the Cairo wall clock beside `created_at`, as it already
   does for a vendor's opening time.
6. Section 2's known gap is out of date: `admin_payout` exists (0103), so a
   rider the company owes can be paid. The line stays as written and support
   records the settlement; the limit left is only that no aggregate has a
   window argument.
