# Rider earnings (Wave 2, approved)

Status: **approved, build against this.** This is the earnings section of the rider plan, written down as its own file so it can be found by that name. The content is the spec Main accepted on Dec 5; it is not a new proposal. It circulated earlier as `rider-wave2-done-spec.md` (sent to Main 12:37:57) and that file is the same spec. The screen is called **"Done"** in the app because that is where a rider lands to look at his money; the earnings content lives here.

## 0. What the plan says a rider's earnings should show

- **One screen, one tap from the Orders screen.** The Orders screen has two big tabs at the top: «طلبات دلوقتي» / "Now" (the existing list) and «اللي خلّصتها» / "Done" (this screen). There is no separate Earnings screen, no Earnings tab, and no bottom bar. Main's decision, 12:35: "Earnings on the Done screen's header instead of its own screen. One tap deep, no extra entry point."
- **Data:** `rider_statement(p_limit, p_before)` — already on main, in `0090_rider_online_and_statement.sql`, extended by 0103. Its five sums are now written once, in `rider_money_window` (0187), which the shift card reads as well, so this screen and the shift card cannot disagree about the same ledger rows. No backend work for this screen.
- **What it returns** (0103 at `2c54feed`): `balance`, `earned`, `collected`, `handed_in`, `paid_out`, and the paged `rows`. `handed_in` sums only negative settlement rows and `paid_out` sums only positive ones, so the two directions never mix. This screen uses `balance` and `rows`.
- **What it shows:** the net position (`balance`) as a header, and the ledger rows under it, paged. Nothing else.
- **What it does not show, and why** (see §8 and §10): no earnings total, no weekly figure, no daily totals, no cash-in-hand figure, no chips, no "what you're owed".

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

No cash total, no earnings total, no weekly figure, no filter chips. Only `balance` and `rows` are shown. Nothing here reads `cashPiasters`. The words "cash", "holding", "in your hand" and "earned" never appear on this screen. "Paid" does not appear either, with one exception: the payout row's own label, "The company paid you" (§3). §7 says why that exception exists and how the test allows it.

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
- Caption, always (14, grey): «اللي حصّلته، ناقص اللي سلّمته واللي اتحسب ليك، وزايد اللي استلمته من الشركة» / "What you collected, minus what you handed in and what was credited to you, plus what the company paid you." This tells the rider it is a net and not what is in his hand, and it accounts for a payout so the number cannot move with nothing on screen explaining it.
  - **The direction is the part to get right, and it is counter-intuitive.** A payout is a positive ledger entry and `balance` is `sum(amount)`, so **a payout moves the number up** — it clears what the company owed him, it does not add money to him. That is why the caption's last term is "plus" and why the payout row's tag reads «بيقلّل اللي الشركة عليها ليك». Confirmed by reading 0103 at `2c54feed`, not derived.
- Negative case, one extra line, only when Call support is configured: «لو عايز تسوّي حسابك كلّم الدعم» / "To settle your account, call support", with a call action. Do not say or imply that it will be paid, and do not say the app will do it: the route is support because support records the settlement, and the screen never triggers a payment. A rider who is owed can now be paid (since 0103 `admin_payout` writes the settlement as a positive row), so this is no longer a "the system can't" caveat. It is "support records it", and the screen still promises nothing.
  - **Both directions get a line, each worded to match the way the money goes** (Main, 6 Dec 2026): the copy above when the company owes him, and «عشان تسلّم اللي حصّلته، كلّم الدعم» / "To hand in what you collected, call support" when he is holding company money. The English avoids the word "holding", which §7 forbids on this screen. Both are gated on the same configured support number, and neither promises anything.
- No button on the header. Colour: neutral for all three states. Green only for the zero tick. No red/crimson (accent is for errors).

## 3. Rows (the list under the header)

- Grouped by day: a day header with the date only. No per-day totals, no delivery counts (no sums are available).
- Each row (64px+, icon + sentence + amount + time):
  - `cash_collected`: 💵 «اتحصّل من العميل» / "Collected from the customer". Amount shown as a plain number. Tag: ⬆ «بيزوّد اللي عليك» / "Adds to what you owe".
  - `settlement`, **split on the sign of `rows.amount`** (since 0103 a settlement row has two directions and they are opposite facts about money):
    - **Negative** — ✔ «سلّمت» / "You handed in". Tag: ⬇ «بيقلّل اللي عليك» / "Reduces what you owe".
    - **Positive** — 💰 «استلمت من الشركة» / "The company paid you". Tag: ⬇ «بيقلّل اللي الشركة عليها ليك» / "Reduces what the company owes you".
    - Read the amount from `paid_out`, which the statement returns as its own positive figure. Do not derive a payout from a `balance` delta.
    - A payout is refused unless the rider is in credit and the amount does not exceed what is owed (0103), so a payout row always clears a debt. Never word or style it as a bonus, a reward or a top-up.
    - The two must never share a row style: a payout rendered as a hand-in is a false statement about money. Use a different icon from the hand-in row, not only a different word. Test both signs.
  - `rider_earning`: 🧾 «اتحسب ليك» / "Credited to you". Tag: ⬇ «بيتحسب ليك» / "Counts in your favour" — direction-neutral, because a rider in credit owes nothing to reduce (Main, 6 Dec 2026). No word "earned", no "paid", no implication of payment.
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
- Error with no data: 📡 «مقدرناش نحمّل. جرّب تاني» / "Couldn't load. Try again", one 56px primary button «جرّب تاني».
- Header failure with rows loaded, or the reverse: each part fails on its own with its own retry, never a blank screen.

## 6. RTL and layout

Amount, order code, phone and dates isolated LTR where mixed with Arabic. Large number must shrink, not clip, for 6-digit amounts at text scale 1.3. Targets 56px. One accent colour. Mid-grey 1px borders.

## 7. Acceptance

Frames EN and AR at 1.0 and 1.3: header positive, negative, zero; negative with and without the support line; rows of every type including "other" and both settlement directions (hand-in and payout); day headers; empty; stale banner; error; See older. Greyscale pass of the three header states and the tag icons.

Tests: header number equals `balance`; sign words match sign; a negative `settlement` row reads as a hand-in and a positive one reads as a payout, both directions asserted from `rows.amount`; the caption's terms and their signs match `balance`'s expression, with the payout as the one term that adds; the forbidden-word grep test passes over the screen's strings, **with one named exception** (below); unknown entry type renders neutral; paging uses the keyset and never refetches page 1; amounts format from piasters (confirm unit); no control without icon + word.

**The forbidden-word exception.** The one allowed use of "paid" is the payout row's label, now "Paid out" / «استلمت من الشركة» (§11.16). The header caption that carried its second use is deleted (§13.19), so the row's label is now the only one. **"earned" is no longer banned in the money column's heading**: Ali asked for the word himself on 8 Dec 2026 ("what he earned"), so `rider_done_col_earned` reads "Earned" / «كسبت» and `test/rider_done_view_test.dart` names it as the second exception. The ban still covers every other string on this screen, including the row labels. The ban exists to stop a payment claim being attached to the `rider_earning` row, and §3 now handles that row on its own (no subline, no implication of payment, and the data cannot support one either way). The payout row is a payment by definition, and "paid" is the plain word for it in the language the rider reads second. So it is exempt rather than reworded. The Arabic payout string contains no payment word at all, so the exemption only bites in English. Any third use of "paid" anywhere else on the screen fails the test.

**The principle behind the exemption** (Main, 6 Dec 2026): it covers a string that names a payment the company actually made, and nothing else. Both exempt strings do that, and they are the same fact said once to the row and once to the total. A third use would be describing something that is not a payout, which is exactly what the ban exists to catch.

## 8. Do not ship

No cash figure, no "what you're owed", no weekly or daily totals, no chips, no limit bar, no promise of payment.

The window exists now, and this screen still does not use it. `rider_money_window(rider, from, to)` (0187) sums one period, and the shift card reads it through `rider_shift_summary` (0188) to show one shift's deliveries, collected, earned and net. `rider_statement` itself is still all-time with only `rows` paged, so there is still no "today" or "this week" figure for this screen to print. A windowed figure here is a separate decision; the shift card is where a period figure lives today.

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
| Column: collected | حصّلت | Collected | `rider_done_col_collected` |
| Column: earned | كسبت | Earned | `rider_done_col_earned` |
| Column: owed | عليك | Owes | `rider_done_col_owes` |
| Support action | اتصل بالدعم | Call support | `rider_done_net_support` |
| Row: collected | اتحصّل | Collected | `rider_done_row_collected` |
| Row: handed in | سلّمت | Handed in | `rider_done_row_settlement` |
| Row: payout | استلمت من الشركة | Paid out | `rider_done_row_payout` |
| Row: credited | اتحسب ليك | Credited | `rider_done_row_earning` |
| Row: other | حركة تانية | Other entry | `rider_done_row_other` |
| Tab 3 | السجل | History | `rider_done_tab_history` |
| Paging | شوف أقدم | See older | `rider_done_older` |
| Empty | لسه مفيش حركات | No entries yet | `rider_done_empty` |
| Error | مقدرناش نحمّل. جرّب تاني | Couldn't load. Try again | `rider_done_error` |
| Retry | جرّب تاني | Try again | `rider_done_retry` |

Strings go in `rider_ar.arb` with the English counterpart and the generated files in the same commit.

## 10. Decisions behind this screen (so nobody rebuilds a cut version)

The figures on this screen changed twice in one hour on Dec 5. Both earlier versions were cut. Build only what is above.

1. **12:35** — plan proposed two header figures: cash in hand and this week's earnings. Main approved earnings living on the Done header. Cut.
2. **12:36:02** — Main cut it to one figure, `collected − handed_in`, labelled as that subtraction. Cut.
3. **12:37:13** — no derived cash total ships. `admin_settle` guards `p_amount > v_bal` against the signed net including earnings, so a rider who collected 200 and earned 150 can have a handover of at most 50 recorded; `handed_in` becomes 50 while he handed over 200 and `collected − handed_in` then reads 150 while he is holding nothing. Also: all four statement figures are all-time with no window (only `rows` is paged), and `cash_collected` is only ever written positive at delivery, so a part delivered then refused leaves its cash in the sum while the correction lands in an entry type `collected` does not read. The guard was filed as its own bug and is fixed: 0103 added `admin_payout`, so a rider who is owed can be paid and a payout lands as a positive settlement row. That does not revive the cash figure; see §8. 0103 also replaced 0090's unfiltered negation — `handed_in` now sums only negative settlement rows and payouts are a separate positive `paid_out` — so a payout does not contaminate `handed_in`.
4. **12:36:59** — the `earned` aggregate does not ship as a figure: "leave it out." `rider_earning` still appears as a ledger row, because the statement returns it as a row. The "not paid" subline Main discussed with that figure stays with the figure, not the row: rows return no `settlement_id` and no method, so a row-level payment claim would be unsupported either way. Do not move it down onto the row.

The result is the header plus rows above: the only figure on the screen is `balance`, and it is called a net position, never cash.

## 11. Build notes (6 Dec 2026)

The build follows this file with the rulings below, all from Main on 6 Dec after
the reviewer and the tester read it against 2c54feed.

1. Section 3's settlement row splits on the sign of `rows.amount` and the two
   directions take a different icon, not only a different word: a check for the
   hand-in, a wallet for the payout. Before the split a payout of 150 read as a
   hand-in of 150, which is a false statement about money.
2. "paid" appears in two strings and the forbidden-word test allows exactly
   those two: the payout row's label (§3) and the header caption, whose own copy
   in §9 ends "plus what the company paid you". Section 7 says a second use
   fails and §9's copy table requires that second use; the copy table wins, and
   `test/rider_done_view_test.dart` names the exception rather than dropping a
   string the spec asks for. The Arabic payout string carries no payment word.
3. Section 3's "read the amount from `paid_out`": the row's amount comes from
   `rows.amount`, the ledger's own signed entry, and never from a `balance`
   delta. `paid_out` is the aggregate of exactly those positive settlement rows;
   this screen does not print it, and does not need it to know a row's direction.
4. Section 3's "when the row has a part reference" cannot be tested: `rows`
   carries no `part_id`. The only test available is `order_code != null`, which
   is exactly when `order_id` is not null (0103:145-152).
5. Section 5's two independent error states cannot happen: `balance` and `rows`
   come from one call. There is one first-load error and one stale-over-data
   banner.
6. Day grouping uses the phone's calendar day. The app carries no time zone
   database and the tech stack allows no new package without Ali, so pinning
   Africa/Cairo by hand would be a fixed offset that is an hour wrong through
   Egypt's daylight saving, at exactly the hour a delivery lands. A rider in
   Egypt on an Egyptian phone gets the Cairo day from the OS. **The server-side
   Cairo wall clock is raised as a separate item for whoever owns the server**,
   not solved here: the fix belongs beside `created_at` in `rider_statement`,
   the way a vendor's opening time already travels as a Cairo wall clock.
7. The earning row's tag is direction-neutral, «بيتحسب ليك» / "Counts in your
   favour", because a rider in credit owes nothing to reduce (Main, 6 Dec 2026).
   The settlement tags keep theirs: each of those names a debt that exists at
   the moment it is written.
8. The settle line appears in both directions and says which way the money goes:
   the hand-in line for a rider holding company money, the settle line for a
   rider the company owes. The same configured support number gates both.
9. Paging holds a generation counter. A page in flight belongs to the load that
   asked for it, and a refresh that lands first voids it rather than letting the
   late page append onto a list it was not computed against: three entries
   arriving during "see older" would otherwise leave rows 98, 97 and 96 missing
   from a screen that looks complete. `test/rider_done_gate_test.dart` is that
   gate.
10. Section 2 and §10.3 as they now read: the payout gap is closed by 0103, so a
   rider the company owes can be paid, and `handed_in` is correct as 0103
   defines it (negative settlement rows only, with payouts in their own positive
   `paid_out`). The support line therefore says support records the settlement
   and promises nothing; it does not say the system cannot.
11. An entry type the app does not know (`other`) gets the neutral tag «حركة على
   حسابك» / "A movement on your account" and no arrow. The direction is not in
   the data, so neither the word nor the arrow may claim one: a rider in credit
   does not owe anything to reduce, and the earlier "Reduces what you owe" said
   he did. The tester's gate still asserts the settlement tags by kind, which
   are known.
12. The balance is re-read when the Done tab becomes visible and when the app
   resumes (Main, 6 Dec 2026). The tab keeps its state across a switch, so a
   delivery that lands while the rider is on the other tab would otherwise leave
   the figure from before it on screen, with no stale marker, because nothing
   had tried to refresh. The reload keeps what is on screen and marks it stale
   if it fails; it never blanks a figure that was right a minute ago. It paints
   the figure the moment it lands: the support number is a separate read, made
   once per view model, and never holds up the number this screen exists to show.
13. `balance` and `rows` are required in `fromJson`. A payload without `balance`
   throws into the existing error state instead of parsing as zero, because a
   zero balance prints "You're square" when the truth is "unknown".
14. The settle line's number is the same `help_whatsapp_number` setting the
   WhatsApp row reads: `loadSupport` fills `phone` and `whatsapp` from the one
   value. Reading it into `whatsapp` alone left the line permanently hidden. It
   is drawn as body text at 18 with a phone icon and a 56px tap target, with no
   fill, no border and no accent colour (§2 "No button on the header", R6), not
   as a button.
15. The frames' fixtures add up: every frame's header is exactly the sum of the
   rows under it, in a plausible day's amounts rather than round numbers, with
   one positive balance carrying a hand-in and one negative carrying a payout.

## 12. The layout pass (7-8 Dec 2026)

The layout rework in PR #513 touched this screen with the rest of the rider
screens. Three rulings from it, recorded so the next person does not read the
shorter strings as drift from §9.

16. **Four row labels shortened, deliberately.** "Collected from the customer"
   became "Collected", "You handed in" became "Handed in", "Credited to you"
   became "Credited", and "The company paid you" became "Paid out". On a 320px
   screen the old labels wrapped to two lines each and pushed the amount away
   from the eye, which is the opposite of the screen's job. §9's table carries
   the new strings. The tags under them are unchanged, so each row still states
   which way the money moved.
17. **The caption went back to §2's wording, and this one is a correction.** The
   same pass shortened the caption to "Collected minus handed in, plus credits
   and payouts", which adds the credits where the balance subtracts them: on the
   frames' own fixture the sentence was 94.00 away from the figure printed above
   it. §2's sentence fits at 320 at text scale 1.3, checked in the rendered
   frames, so it is the one that ships. A test now requires the caption to name
   all four terms, to contain exactly one "plus" (زايد in Arabic), and for that
   plus to come after the credits, so Ali can reword the sentence freely while a
   flipped sign fails.
18. **The app bar follows the tab.** It said "Orders" over a ledger of money,
   so nothing above the fold named the screen a rider was on. It is now "Orders"
   / «الطلبات» over the live deliveries and "My money" / «فلوسي» over the
   account. A single title could not be right for both tabs, which is why this
   is per-tab rather than a rename of the screen. The first title tried on that
   tab was "Earnings" / «أرباحي», and it is rejected: «أرباحي» reads as "my
   profits" while the figure directly under it is what the rider owes the
   company, and "earned" is one of the four words §7 bans on this screen. The
   top-right link in the same bar already says «حسابي» / "Account", so "your
   account" would have been the same word twice pointing at two places.

## 13. Ali's call on the copy, and the three tabs (8 Dec 2026)

He looked at the frames at 05:49 and rejected them: "i need the rider to know all
of his collection in row + what he earned + what is it for me just it nothing
else nothing more without this much of talking". The rulings below are Main's,
relayed from that message; they supersede the rows of §3 and §9 they touch.

19. **The caption and the tags are deleted, not shortened.** The header keeps the
   label, the figure and one short line saying which way the money goes, and
   nothing under it: the caption and the zero subline are gone. The two row tags
   ("Adds to what you owe", "Counts in your favour", and the payout's own) are
   gone with them. A row now says what it was, when it was, and its numbers.
20. **An order's line carries three figures: Collected, Earned, Owes**
   («حصّلت» / «كسبت» / «عليك»). "Earned" is Ali's word, so §7's ban no longer
   covers that heading; every other string keeps it. A row that is not an order
   (a hand-in, a credit, a payout, anything the ledger grows later) fills only
   the last column with its own amount: it has no collection and no earning, and
   a zero in either would be a claim the ledger never made.
21. **Those three figures are the server's** (`supabase/migrations/0147`). Each
   row of the page carries its order's collected, earned and net, summed in SQL
   over the rider's whole ledger for the order ids on the page, so a split
   order's two cash rows and its one earning row are one order's figures and an
   order straddling a page boundary is still complete. `net` is the sum of every
   non-settlement amount on the order, which is what makes
   `sum(net) + sum(settlements) = balance` hold: the row cannot disagree with the
   header above it. `supabase/tests/106_rider_statement_order_totals.sql` holds
   both properties, and `packages/rider/test/rider_earnings_money_test.dart`
   reads the same numbers off the rendered screen.
22. **The home is three tabs: Live / Money / History**
   («الطلبات» / «فلوسي» / «السجل»), with the profile still the corner entry in the
   bar. Live is what the Now tab was. Money is this screen. History is what the
   rider has finished: order code, when it ended and how it ended, and no amount
   of any kind, because what a delivery was worth is the money tab's question.
   History needed its own read (`supabase/migrations/0148`): `rider_orders` drops
   a part the moment it is terminal, by design, so it cannot answer this, and a
   ledger row carries no status and no delivered time.
23. **The bar title follows the tab.** "Orders" / «الطلبات» over the live
   deliveries, "My money" / «الفلوس» over the money, "History" / «السجل» over the
   history. The Arabic money title is «الفلوس» and not «فلوسي» because the tab
   chip one line under it already says «فلوسي», and the same word twice, one
   above the other, reads as a mistake. §12.18's «فلوسي» for the bar is
   superseded by this.
24. **The support line is one action, not a sentence**: "Call support" /
   «اتصل بالدعم», the same words whichever way the money has to go, at the
   weight of the order code. Ali complained about prose explaining the numbers,
   not about something he can do. §2's two long directions are superseded.

25. **A credit prints with a minus in the Owes column; nothing prints a plus.**
   The column carries what the line does to the balance, so a hand-in, a credit
   and an earning print as «−100», muted and without the weight a debt figure
   carries, and an order's net, a payout and a collection print bare. Before
   this, a hand-in of 100 printed as a bare 100 in the column headed «عليك»,
   which read as another 100 owed. The balance above the list never carries a
   minus: it is a magnitude with its direction in words.
26. **One order, one time.** An order's line is dated by the last terminal event
   on the rider's own parts of it, which 0147 returns as `ended_at`, and the
   history tab dates the same order from the same event. Before this the money
   line was dated by the newest ledger row, which is the earning, minutes after
   the delivery, so MK-4462 read 4:02 PM on one tab and 3:30 PM on the other. A
   row that belongs to no order is dated when it was written.
27. **History is one line per order**, and an order is in it only when every
   part of it the rider carries is terminal. A two-vendor order was printing
   twice with the same code, and an order with one bag delivered and one still
   on the bike was showing as finished. 107 holds both.
28. ~~**The three column words are on every row**~~, and a hairline separates
   two lines of the same day. **Reversed by 33**: the words are now printed once,
   in a pinned heading row above the list. The grouping fix and the hairline
   stand.
29. **An order's line carries the order's icon**, not the icon of whichever
   ledger row happened to be newest, which gave two identical order lines two
   different icons. A row that is not an order keeps its own.
30. **A figure lays out left to right even on an Arabic screen.** A leading
   minus is a neutral in the bidi algorithm, so an RTL paragraph moved it to the
   right of the number and the hand-in printed as "100-" instead of "−100".
31. **A fixture must be a day that can happen.** Every delivered order earns
   something (0105 writes the earning on the part delivered first), so a frame
   showing collected 62.50, earned 0 and owes 62.50 is a fixture fault, not a
   layout: it teaches a reader to distrust the column. History and money must
   also agree on the same order, so a day cannot show an order cancelled in one
   tab and earning in the other.

32. **The label above the balance is gone, and the balance box is tight.** The
   five-word line under the figure said what the figure was to a rider who had
   tapped a tab called "Money"; it cost a line of height on every one of the
   three tabs. Deleting it and taking the card's vertical padding from 16 to 8
   is what puts a ledger row above the fold at 1.3, which hoisting the column
   words alone does not.
33. **The three column words are printed once, in a heading row above the list,
   and that row is pinned.** Per-row words cost a line per row and left a blank
   heading over a hand-in, which read as a missing cell. Pinned, because the
   words are the only thing that says which column is which: six rows down, an
   unpinned heading is three unlabelled numbers and a scroll back up. The row
   paints the screen's own background so a day line passing under it is covered.
34. **The tab strip sizes each chip to its own word, and draws its labels
   slightly smaller when they would not fit.** Three chips at the old equal
   thirds got 88.7 points each, and "History" at 1.3 text scale needs 128, so it
   was cut at the strip's edge with the selected chip's corner outside the track
   - in the committed frames. Now each chip is as wide as its word, and on a
   320-point phone at 1.3 the strip draws its own labels at about 1.05 so all
   three are whole: 292 points of words in English and 309 in Arabic against the
   272 the strip has. Only the text is scaled, so every chip keeps its 48-point
   tap target. A scroll was the other way to keep them whole; it puts the third
   word off the edge, which is the defect it would be replacing.
35. **The presence pill is one slim line in the screen's frame above the tabs.**
   Not a bordered capsule and not a card: one line of height, a 48-point tap
   target, the state word and "Go offline" when he is on, and the same words,
   place and dialog on all three tabs. "Am I taking work" is not a fact about a
   tab.
36. **A money line is keyed on the order's id, not on its code.** The code is six
   hex characters a rider reads; two orders can share one, and the list silently
   collapsed them into a single line. 0147 returns `order_id` and the screen keys
   on it, falling back to the code only for a payload captured before the id was
   in it.
37. **0147's identity comment names the rows that belong to no order.** Written
   as `sum(net) + sum(settlements) = balance` it is false: a credit or a payout
   adjustment on no order is in the balance and in neither sum. The identity is
   `sum(net over every order) + sum(amount where order_id is null) = balance`,
   and the screen reconciles with a credit row on it only because that row
   prints its own amount.
38. **An order's end is the latest event in time, not the highest event id.**
   `order_events.id` is a bigserial and is not monotonic with time: an event can
   be written after a later one. Both functions picked the highest id and dated
   an order an hour early when they did. Both now order by `ev.at desc, ev.id
   desc`, the id only breaking a tie.
39. **An order has no end while a bag of it is still with the rider.** 0147
   returned `ended_at` for an order whose second bag was still on the bike, which
   dated a live order as finished and moved the date when the second bag landed,
   across midnight if it landed late. It is null until every part he carries is
   terminal, the same predicate 0148 uses for history. The money line then shows
   the code and no time and sits under the day its cash was collected; when the
   order ends it gains the end time and moves to the day it ended.
