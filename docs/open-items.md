# Open items after the app build

Ali, 7 Dec 2026: "add them as noted in the repo just it so we will working on them later okay". This is that list: the questions still open and the work that is parked, written down so nothing is lost while the app waits.

One item each. Each one says what the question is, why it is open, and what would settle it. Tick a box when it is answered or done.

Business-rule questions keep their own home: section 0 of `docs/rules-v1.md`, and the "Open questions for Ali" section at the end of `tasks.md`. This file does not move or replace them.

## Questions for Ali

- [x] **Which steps a rider should hear about.**
  Today a rider's phone rings for one thing: the second bag on an order he is already carrying (0133). Every other step shows on his list when he opens the app. Whether a claim, a ready bag, or a cancel should also reach his phone is a decision nobody has made, and each push spends a rider's attention.
  Settled by: Ali naming the steps a rider should hear, or saying the list is enough.

  Answered, 8 Dec 2026. Ali: "Rider pushes: exactly two per order, the two that need him to move. The order is assigned to him, and the food is ready for pickup. Nothing else pushes; he sees the rest when he opens the app." Built in 0149, merged in #555: `rider_assigned` and `rider_ready`, hung on the part row so no path can move an order onto a rider and say nothing. 0133's second bag stays, so a two-bag order can still send three; that departure from "exactly two" is deliberate and Ali has not been asked to remove it.

- [x] **A tap on a bag push.**
  A tap opens the rider home, where the order is listed, not that one order, because the rider home has no way to open focused on an order. A rider who taps "another bag is ready" is still one tap away from the bag he was told about.
  Settled by: Ali saying a tap should open that order. If yes, it is app work.

  Done, 8 Dec 2026, in #556. Whichever side the app is showing, a rider push now sets the side to rider and keeps the bag the push names, and the rider home opens that card as soon as its list has it. It covers 0133's second bag and both of 0149's steps. `send-push` now sends `part_id` as well, because a rider's card is one part and a two-bag order is two cards, and the extra key is additive: an old app ignores it.

- [ ] **The cancel copy on the order screen (review item F4), and whether cancel is offered there at all.**
  The state-by-state review left the cancel card's wording open. F2 already stopped the card showing on a finished order, so what is left is the sentence a customer reads, and the larger question under it: does this screen offer cancel, or does cancel live only in the order's menu.
  Settled by: Ali reading the sentence and saying whether the screen keeps a cancel control.

- [x] **A vendor rejecting a part the system accepted.**
  A part whose products all need no preparation is accepted at placement, by the system, so a rider can be sent at once (0119). `vendor_order_action` allows accept or reject only while a part is at `placed` (0058), so once the system has accepted, the vendor cannot reject it, not even before a rider is assigned. If the kitchen has run out, the vendor's route today is to mark the items unavailable.
  Settled by: Ali saying whether a vendor may reject an auto-accepted part before a rider takes it, and what the customer sees if they do.

  Answered, 8 Dec 2026. Ali: "A vendor may reject an auto-accepted order up to the moment a rider is assigned. After assignment he still cannot, admin cancels as today. Before a rider moves it costs nothing; after, it costs him a trip and the customer waits longer." Built in 0150, merged in #553: the guard is the rider, not the status, so a rejection is allowed from placed, accepted, preparing and ready while no part of the order carries a rider.

- [x] **Cancelled orders in the admin counts.**
  The vendors list's "Orders today" counts every order placed today that has a part at that vendor, cancelled or not (0138). The rider figures on the admin dashboard raise the same question.
  Settled by: Ali saying whether a cancelled order counts in those numbers, and if it does not, which figures change.

  Answered, 8 Dec 2026. Ali: "Cancelled orders: drop them from the rider figures entirely, so a rider is never credited for an order that was cancelled. Keep them in orders today, but on their own line rather than mixed into the total, so the count is still visible." Built in 0151, merged in #554: `admin_rider_economics` stops counting them, `orders_today` gains `orders_today_cancelled`, and `cash_held` is untouched because it is a balance and not a period figure.

- [ ] **Options on a product: sizes, tastes, choices, add-ons, per-item notes.**
  Task 1.9 sells an item with "options if the spec adds them (none agreed yet, ask before adding)". The Fast study is the evidence for why they are worth having: the live Tanta menu has 7 categories and 61 items, and the sampled item carries 3 sizes and 22 add-ons with Arabic and English names on each. That is the depth the market expects; the cost is a product model, a screen, and the price rules that go with them.
  Settled by: Ali saying whether v1 sells items with options, and if yes, which kinds.

## Parked work

- [ ] **Vendor renaming, re-categorising and archiving a menu item.**
  The database side is in (0116): a rename, a move to another category, and an archive all go through the same approval queue as a price change, with tests. No vendor screen proposes one yet, so a vendor still cannot ask for it.
  No decision needed. It is a screen to build.

## Multi-vendor app gaps (found in the multi-vendor cart audit, 9 Dec 2026)

The audit ran read-only against a real database with the flag on. The server side holds: one order, one part per vendor, the fees, vendor isolation and the rider claim. Four app-side gaps did not. None is fixed; they are written here as future work. The first two are what a customer and a rider see while the order is moving, the last two what the customer sees after it is done.

- [ ] **1. The customer is never told the first bag arrived.**
  A two-vendor order is one order with one part per vendor, and the order's status is derived from its parts: `derive_order_status` returns the earliest step among the parts still moving (`supabase/migrations/0026_status_event_guards.sql:4-40`). When the rider delivers the first vendor's bag while the second is still out, the order's status does not change, and the push trigger fires only when it does (`supabase/migrations/0047_push_notifications.sql:75-80`). So the customer sees the order sit at one step while half of it has arrived, and nothing in the app says a bag landed.
  The tracking screen is not the gap: it already draws one card per part, with tabs when there is more than one (`packages/orders/lib/src/presentation/order_tracking_screen.dart:257-270`), and its headline takes the slowest part still moving (`packages/orders/lib/src/domain/order_tracking.dart:227-236`).
  A correct fix has to make a part's arrival reach the customer and stop the derived status hiding a finished part. Rule 6 still holds - a push exists only because an order changed state - so the work is a status-model change on the server, not a new way to send a push.

- [ ] **2. The rider app shows one multi-vendor order as two separate jobs.**
  The server gives the whole order to one rider and joins the second bag to the rider already carrying the first (0133). But `rider_orders()` builds one card per open part (`supabase/migrations/0111_rider_orders_open_parts_first.sql:27-56`), and the rider home renders that answer as a flat list (`packages/rider/lib/src/presentation/rider_home_view_model.dart:34`), so a two-vendor order reads as two jobs. The card does carry `other_parts_in_flight` (`supabase/migrations/0157_rider_card_address_details.sql:61`), but nothing in Dart or TypeScript reads it, so the only signal that a second bag joined is the push.
  A correct fix has to show one job with its pickups and handle the second bag inside it: which card the rider works from, what the list does with the second part, and what a tap on the second-bag push opens. The card field already answers "is another part in flight", so the missing half is the app side.

- [ ] **3. A past order row names one vendor and shows the whole order's total.**
  On the Orders tab a two-vendor order reads as one shop: the card's title is the first part's vendor name, and the line under it is the whole order's item count and `total_payable`. For a mixed order that reads as a single vendor charging both vendors' money.
  Code: `packages/orders/lib/src/data/orders_mapper.dart:94-108`. `pastOrder` takes `parts.first` for the name (line 98) and `order['total_payable']` for the total (line 105), and the comment at 94-95 records this as what the row's meta line reads. The card that prints it is `packages/orders/lib/src/presentation/widgets/past_order_card.dart:36` for the name and 49-58 for the date, items and total.
  A correct fix has to keep the row honest in both cases: the name has to say the order held more than one vendor (or the row has to carry one line per vendor), and the total has to read as the order's total rather than one vendor's. The figure stays the server's, with no arithmetic in the widget.

- [ ] **4. Order again on a mixed past order comes back with one vendor's items.**
  The button refills the cart from the first vendor only, so a re-order of a two-vendor order arrives short. The other vendors' units are counted as skipped and the customer is told "Some items are no longer available. N items were left out.", which blames the menu for a limit the app applied.
  Code: `packages/cart/lib/src/domain/reorder_use_case.dart:31-73`. `keepVendor = byVendor.keys.first` (line 40), every line of another vendor is counted as skipped (lines 51-58), then the cart is cleared and refilled with what is left (lines 64-71). The comment at 21-24 records the one-vendor-per-cart rule it was written for (Ali, 9 Dec 2026, Telegram 84150019 point 5). The message is `reorderSkipped`: `packages/cart/lib/l10n/cart_localizations_en.dart:340-350` and `packages/cart/lib/l10n/cart_localizations_ar.dart:335-338`.
  A correct fix has to put every vendor's items back when the cart takes more than one shop, and say plainly which items were left out because the menu no longer has them and which because the cart holds one vendor.

## To report to Ali

- [ ] **The measured performance numbers.**
  Measured, not yet told to him:
  - rider orders list: 186ms to 14ms
  - admin orders page: 102ms to 10ms
  - dispatch rider picker: 239ms to 24ms
  - perf check: 40 polls in 112ms, against a 1500ms budget

  Settled by: sending them and hearing whether any screen needs another look.

## Play release blockers

- [ ] **Two more testers.**
  10 of the 12 testers Play needs are opted in, so the closed-test clock has not started.
  Settled by: two more people joining the test.

- [ ] **The privacy and deletion pages name an address with no mailbox.**
  `privacy@marketak.com` is the contact in `packages/legal/assets/legal/privacy.en.md` and `privacy.ar.md`, and there is no mail server behind it, so a store reviewer or a user writing there gets nothing back.
  Settled by: a real mailbox or a real address, then both files updated in both languages.

- [ ] **The approved Arabic for the translate route has no screen.**
  `TRANSLATE_ROUTE` is `"off"` in `workers/menu-photos/wrangler.toml`. Ali approved the Arabic for the menu reader's messages on 6 Dec, but the app has no screen that shows a translated menu, so turning the route on would produce text with nowhere to live.
  Settled by: the screen, or Ali saying where a translation should appear. Then the route can be turned on.

## From the Fast study (competitor teardown, 8 Dec 2026)

Ali, 8 Dec 2026 (Telegram 76914610): "see what we can learn from them added to the future work in the repo so we can work on it later okay". The study is a teardown of Fast (`fastapp.live`): customer app 1.9.275, the Fast Vendor app and the web console. The teardown itself is a separate document and is not in this repo; this is the part worth acting on. Nothing below is decided and nothing is built.

### The pricing finding is a rule, not a competitor story

Fast prices on the phone. Its item screen discounts only the base size while the basket discounts the whole unit, so the same order reads 115 on one screen and 112.5 on the next. Add-on quantities are dropped on the way to the basket, so a customer who picks three pays for one. The promo value is sent raw, so a 20% code can reach the server as 20 EGP off. The payment total leaves delivery out. The customer sees one price and pays another, which is the one defect a food app does not survive.

We already do this the other way, and the study is the evidence for keeping it that way: `AGENTS.md` says the app never trusts the client, and totals, fees, promos, dispatch and ledger entries are computed on the server. That has to stay true on every new surface that shows money, not only at checkout: the screen renders the server's figure and does no arithmetic of its own. Read this before building a screen that prints a total, a discount or a per-item price.

### To copy (parked work)

- [ ] **Home order: location, then one clear choice, then offers.**
  Lands on the home screen (1.6, 5.1 to 5.5). Fast puts the delivery area first, because the area sets the fee and what is available, then one choice, then the offers. Ours should read in that order in Arabic too, with the primary choice first in reading order. The defects the study found on that same home are in the list below.

- [ ] **Counts at a glance on the vendor board.**
  Lands on the vendor order list (4.2, 4.3). Fast's first vendor screen is four status counts, so a vendor sees the day's workload without opening a list. Keep that, and keep it small: those cards take about 40% of Fast's screen and leave the list blank underneath. Ours: one compact count row above the list, in the order the status config gives them.

- [ ] **Menu depth: sizes, tastes, choices, add-ons, per-item notes.**
  Lands on product details (1.9), and only after Ali answers the options question above. The study's evidence that the market expects it: the live Tanta menu has 7 categories and 61 items, and the sampled item carries 3 sizes and 22 add-ons with Arabic and English names on each.

### Do not reproduce (each one is already a rule; check it on the frame)

- [ ] **Status cards in the wrong order.** Fast's board reads out for delivery, pending, in progress, completed. Ours: the cards and their order come from the status config table (Rule 6), never a hardcoded list in a dashboard.
- [ ] **Status colours that mean the wrong thing.** Fast paints in progress green and completed blue. Ours: colours are semantic tokens, green is done, and the card carries the status word too, so colour is never the only signal.
- [ ] **Availability as a bare colour.** A menu row in Fast ends in an unlabelled green or red dot; nobody can tell whether it means available, discounted or paused. Ours: a labelled switch or a status pill with text (4.6).
- [ ] **Icon-only navigation.** Fast's customer tabs have no labels, and its vendor bar gives orders a house icon and the menu a document icon. Ours: labelled tabs and one icon set, Material Symbols Rounded (`docs/design/brand-v1.md`).
- [ ] **Blank screens instead of states.** Zero orders in Fast is a white page. Ours: loading, empty, error and offline states on every screen, from `shared_ui`.
- [ ] **Notifications with no time and no unread state.** Fast's notification screen is a marketing feed with no timestamps. Ours: a push exists only because an order changed state (Rule 6), and the tile carries a time and an unread state.
- [ ] **A modal in front of login.** Fast blocks its dashboard login with an audio setup dialog that has no close control. Ours: setup lives in settings, never on the way in.
- [ ] **A form in one language in a two-language product.** Fast's dashboard login is English only in an Arabic-first product. Ours: both languages in the same commit, RTL checked (Rule 2).
- [ ] **Font and icon sprawl.** Fast ships 20 or more font families and four icon styles. Ours: Cairo and one icon set, sizes from `core/theme`.
- [ ] **An admin grown by adding screens.** Fast's console has 209 entries, with a printer test sitting beside daily orders. Ours: task-based groups in the admin dashboard (Milestone 3), and a new screen only when a task needs one.

### Proposed, not decided

- [ ] **How long an order has been waiting, on the rider's list.**
  Ali has this and has not answered. Fast's board has no urgency: a pending order looks the same at one minute and at twenty. On the rider's open list (2.4, 2.6) each order could show how long it has been waiting, because that is what a rider picks his next job on. It is the order's own placement time, so nothing new on the server.
  Settled by: Ali saying yes or no. If yes, it is app work on the rider list.

### What the study can and cannot support

The customer app's visual claims rest on one marketing mockup and 266 px store screenshots. No authenticated dashboard was captured, no usability test was run and no analytics were available, so the study's scores are heuristic. The pricing findings are confirmed in the app's own code and payloads, so those are real. Read the layout opinions as informed guesses, and check them against our own spec before building anything on them.
