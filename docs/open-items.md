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

- [x] **Options on a product: sizes, tastes, choices, add-ons, per-item notes.**
  Task 1.9 sells an item with "options if the spec adds them (none agreed yet, ask before adding)". The Fast study is the evidence for why they are worth having: the live Tanta menu has 7 categories and 61 items, and the sampled item carries 3 sizes and 22 add-ons with Arabic and English names on each. That is the depth the market expects; the cost is a product model, a screen, and the price rules that go with them.
  Settled by: Ali saying whether v1 sells items with options, and if yes, which kinds.

  Built, and the question was never answered: Ali was never asked whether v1 sells items with options, so the decision is still his even though the work is in. Sizes are variants (`0076`), choices and add-ons are option groups with a single-answer or many-answer kind and a min and max (`0004`, `0168`, `0171`), the per-variant override is `option_variant_prices`, and the line price is the server's (`0164`, `0165`, `0167`, `0172`); the item page shows the server's figure for the configured line and adds nothing itself. The vendor's item sheet proposes them through the approval queue (`submit_item_options_edit`, 0171) and an admin approves them like any other menu change. Per-item notes are a column and an argument that no screen sends: `order_items.note` exists (`0006`) and `place_order` stores a per-line note (`0035`, `0165`), but the app's only note is the order-level special request, which rides on the first line of each vendor part, and per-item notes are explicitly deferred. What is left is not a build: nobody has shown Ali the option editor, and the launch menus are still authored without choices, so the feature is on and unused. Because this was built without a decision, the spec had no entry for it; `docs/spec-v3.1.md` now records the feature and says the decision is missing, and Ali may still want it changed or removed.

## Parked work

- [ ] **The two customer controls the dashboard is missing: block, and waive a refusal debt.**
  Both are decided and neither is built. `users.is_blocked` exists, `place_order` refuses a blocked customer with `place_order:blocked`, and nothing writes the column: the Customers screen lists who is blocked and offers no control, so blocking a customer means SQL. The same screen is where Ali sees the refusal flag and decides, which is the half that is built. Separately, a customer's unpaid refusal debt blocks their next order (`place_order:outstanding_debt`) and no admin action clears it: `admin_settle` takes riders and vendors only, so the only ways out are the customer paying or SQL.
  Settled by: a block control and a waive control on the Customers screen, both writing an `audit_log` row, with a ledger `adjustment` for the waiver so the balance walks to zero rather than the row being edited.
  No decision needed for the waive, which rules-v1 Q23 already settles. The block needs Ali's word on what it should do to a customer mid-order.

- [x] **Vendor renaming, re-categorising and archiving a menu item.**
  The database side is in (0116): a rename, a move to another category, and an archive all go through the same approval queue as a price change, with tests. No vendor screen proposes one yet, so a vendor still cannot ask for it.
  No decision needed. It is a screen to build.

  Done. The menu board proposes all three (`web/src/features/menu-board`): a rename and the preparation switch in the item sheet, a move by dragging a card to another section or through the move dialog, and an archive from the card's actions. Each is one pending row an admin approves, the live item does not move until then, and the card carries a waiting mark in the meantime. One pending change per item at a time, so a vendor that has already queued a price change sees that the next one waits.

- [ ] **A vendor that runs out mid-order has no way to say which item.**
  The agreed flow (rules-v1 6.3, Q22) is that marking an item unavailable tells the customer and cancels that item after 3 minutes. What exists is the switch alone: it stops the item being ordered again, and nothing touches an order already placed. The vendor's routes are to reject the whole part while no rider is assigned, or to ask Ali to cancel the order. This is the largest gap on the vendor side and `docs/spec-compliance-review-v1.md` carries the same finding.

- [ ] **A vendor cannot tell why it was paid for refused food.** (half done)
  The money side is right: a refused non-returnable part credits the vendor the refused food (`refusal_food_due`, 0024). The payouts screen now names it: refused food is its own line in the breakdown (0321), each refused order carries a "Refused order" tag in the statement, and a plain line says Marketak still pays for the food. What is left is the other half. The refusal cancels the part and stamps its lines cancelled (0065), so the day's history shows a cancelled part with no items and counts it as lost, while payouts credits the same order's food. A vendor reading both screens still sees one order counted twice, in opposite directions. No decision needed: the part needs a refused mark the vendor can read, and the history needs to stop calling that food lost.

- [ ] **A vendor cannot add a branch, and cannot move one.**
  A branch's location and active flag are Marketak's (0051), and the first branch is created with the vendor (0055), so a vendor that opens a second shop has to ask. The schema already allows several branches per vendor with their own hours and preparation time. No decision needed: it is an admin screen and two fields, or a vendor screen with its own approval.

## Staff sign-in (checked on the test project, 10 Dec 2026)

- [x] **1. An email-and-password staff login has no `public.users` row, so the first admin and vendor owner cannot be created.**
  The profile trigger creates a row only when the auth provider is `google` or `apple`. A staff login made with email and password gets no row, lands on "This login is not linked to a store yet", and `save_profile` answers `save_profile:profile_missing`. Without the row, `admin_assign_vendor_staff_by_email` answers `vendor:user_not_found`, and `admin_create_rider` answers `admin_money:user_not_found`; production cannot create its first admin or vendor owner this way.

  Two ways out, neither chosen: keep email and password, relax the `users.auth_provider` check to accept `email`, extend `create_user_shell` to every provider except `anonymous`, and add a backfill plus a SQL test; or move staff to Google sign-in, where the trigger already works, and add a backfill plus a Google button in the dashboard. The full fork is in `docs/production-go-live.md`, part 12 J.

  Recorded, 10 Dec 2026. Not scheduled. Ali chose to note it, not fix it.

  Fixed, 15 Dec 2026: Ali decided email and password is a supported provider, and
  `supabase/migrations/0191_profile_row_on_every_sign_in.sql` takes the first way
  out. It accepts `email` as a provider, makes the trigger fire on the sign-in as
  well as on the insert, and backfills the accounts already in this state. A
  password login now gets its `public.users` row on the next sign-in, so the
  first admin and the first vendor owner can be created without SQL, and
  `docs/production-go-live.md` parts 6 and 8 work as written. What it does not do
  is say who may be an admin: that is still a `user_roles` row granted by an
  existing admin.

## Multi-vendor app gaps (found in the multi-vendor cart audit, 9 Dec 2026)

The audit ran read-only against a real database with the flag on. The server side holds: one order, one part per vendor, the fees, vendor isolation and the rider claim. Four app-side gaps did not. The two customer-side gaps are now fixed (items 1 and 3 below, plus the re-order gap at item 4); the two rider-side ones are open and are written here as future work. Each entry keeps its original text and says what changed.

- [x] **1. The customer is never told the first bag arrived.**
  A two-vendor order is one order with one part per vendor, and the order's status is derived from its parts: `derive_order_status` returns the earliest step among the parts still moving (`supabase/migrations/0026_status_event_guards.sql:4-40`). When the rider delivers the first vendor's bag while the second is still out, the order's status does not change, and the push trigger fires only when it does (`supabase/migrations/0047_push_notifications.sql:75-80`). So the customer sees the order sit at one step while half of it has arrived, and nothing in the app says a bag landed.
  The tracking screen is not the gap: it already draws one card per part, with tabs when there is more than one (`packages/orders/lib/src/presentation/order_tracking_screen.dart:257-270`), and its headline takes the slowest part still moving (`packages/orders/lib/src/domain/order_tracking.dart:227-236`).
  A correct fix has to make a part's arrival reach the customer and stop the derived status hiding a finished part. Rule 6 still holds - a push exists only because an order changed state - so the work is a status-model change on the server, not a new way to send a push.

Fixed in 0162, on the server as this entry asked. `orders.parts_delivered` counts the bags that reached a terminal normal step, written with `derived_status` by `apply_order_event`, and the one writer that already speaks to the customer speaks on that too, so a first bag that lands sends its own push. A change that also finishes the order is still announced by the status push alone, so a one-bag order sends one push and not two. The active order card reads the same count and shows "1 of 2" (`packages/orders/lib/src/data/orders_mapper.dart`, `packages/orders/lib/src/presentation/widgets/active_order_card.dart`). The derived status still takes the earliest moving part, which is what the entry called correct.

- [x] **2. The rider app shows one multi-vendor order as two separate jobs.**
  The server gives the whole order to one rider and joins the second bag to the rider already carrying the first (0133). But `rider_orders()` builds one card per open part (`supabase/migrations/0111_rider_orders_open_parts_first.sql:27-56`), and the rider home renders that answer as a flat list (`packages/rider/lib/src/presentation/rider_home_view_model.dart:34`), so a two-vendor order reads as two jobs. The card does carry `other_parts_in_flight` (`supabase/migrations/0157_rider_card_address_details.sql:61`), but nothing in Dart or TypeScript reads it, so the only signal that a second bag joined is the push.
  A correct fix has to show one job with its pickups and handle the second bag inside it: which card the rider works from, what the list does with the second part, and what a tap on the second-bag push opens. The card field already answers "is another part in flight", so the missing half is the app side.
  Built. The card carries the order it belongs to and the order's headline step (`supabase/migrations/0161_rider_card_order_identity.sql`), and the home groups the parts into one job per order (`groupIntoJobs`, `packages/rider/lib/src/domain/rider_job.dart`), drawn by `rider_job_card.dart`. Opening a job still leads to one bag at a time; that is the separate entry below.

- [ ] **Rider job detail: one order, two bags, one action.**
  The rider home list already shows one card per order with both pickups (PR 608), but opening it still leads to one bag at a time, with a separate swipe for each bag. There is no job-level screen.
  The intended screen is one job with both parts, one numbered route rail and one swipe to confirm the next pickup. Reuse that same component for a queued second order when batching is on. The mockups show the two-bag job and the later queued-order state: [two bags](wireframes/rider-job-two-bags.png) and [queued second order](wireframes/rider-job-queued-second-order.png).
  Two decisions block the work. First, the figure a job screen shows. `cash_to_collect_piasters` is sent as null whenever another part of the order is in flight, and the order's own figure (`order_cash_piasters`, 0161) is not printed on the job card on purpose: it covers bags still with another shop, and no single door pays it (`packages/rider/lib/src/domain/rider_job.dart`, `RiderPartCash`). So the server now sends a job total, and what a job screen should show with it is the decision. Second, the second bag's pill says "Ready to collect" while the first says "Ready for pickup"; those read as the same state, so the second needs different words.
  `rider_max_active_claims` stays at 1 at launch, so the queued-job section will not render yet. Build the screen queue-shaped now, so turning batching on later extends it instead of requiring a rewrite.

- [x] **3. A past order row names one vendor and shows the whole order's total.**
  On the Orders tab a two-vendor order reads as one shop: the card's title is the first part's vendor name, and the line under it is the whole order's item count and `total_payable`. For a mixed order that reads as a single vendor charging both vendors' money.
  Code: `packages/orders/lib/src/data/orders_mapper.dart:94-108`. `pastOrder` takes `parts.first` for the name (line 98) and `order['total_payable']` for the total (line 105), and the comment at 94-95 records this as what the row's meta line reads. The card that prints it is `packages/orders/lib/src/presentation/widgets/past_order_card.dart:36` for the name and 49-58 for the date, items and total.
  A correct fix has to keep the row honest in both cases: the name has to say the order held more than one vendor (or the row has to carry one line per vendor), and the total has to read as the order's total rather than one vendor's. The figure stays the server's, with no arithmetic in the widget.

  Fixed on the row's meta line. `pastOrder` now carries `vendorCount` from the parts (`packages/orders/lib/src/data/orders_mapper.dart:140`), and `PastOrderCard` prints `pastOrderMetaWithVendors`, which says how many shops the order came from, whenever the count is above one; a single-vendor order reads exactly as it did (`packages/orders/lib/src/presentation/widgets/past_order_card.dart:28-42`). The title is still the first vendor's name, so the row now reads "first shop, and 2 shops, 3 items, EGP 250", which is honest about the total being the order's. One line per vendor is the other shape the entry allowed and it is not what was built.

- [x] **4. Order again on a mixed past order comes back with one vendor's items.**
  The button refills the cart from the first vendor only, so a re-order of a two-vendor order arrives short. The other vendors' units are counted as skipped and the customer is told "Some items are no longer available. N items were left out.", which blames the menu for a limit the app applied.
  Code: `packages/cart/lib/src/domain/reorder_use_case.dart:31-73`. `keepVendor = byVendor.keys.first` (line 40), every line of another vendor is counted as skipped (lines 51-58), then the cart is cleared and refilled with what is left (lines 64-71). The comment at 21-24 records the one-vendor-per-cart rule it was written for (Ali, 9 Dec 2026, Telegram 84150019 point 5). The message is `reorderSkipped`: `packages/cart/lib/l10n/cart_localizations_en.dart:340-350` and `packages/cart/lib/l10n/cart_localizations_ar.dart:335-338`.
  A correct fix has to put every vendor's items back when the cart takes more than one shop, and say plainly which items were left out because the menu no longer has them and which because the cart holds one vendor.

  Fixed in both halves. `ReorderUseCase` now reads every vendor's menu and puts each vendor's lines back, up to `ReorderLimits.vendorLimit`, which is the dashboard's `max_vendors_per_cart` when the flag is on and one vendor when it is off (`packages/cart/lib/src/domain/reorder_limits.dart`, `packages/cart/lib/src/domain/reorder_use_case.dart:30-45`). A line its vendor is past the limit for is counted as `skippedVendors`, apart from `skipped`, which stays the items the live menu no longer offers, so the customer is no longer told the menu is missing something the app withheld (`packages/cart/lib/src/domain/reorder_message.dart`).

## Spec review findings (from docs/spec-compliance-review-v1.md)

The spec review (PR 588, read only at `ddf2c581`) checked the app against `docs/spec-v3.1.md`, `docs/rules-v1.md`, `docs/schema-v1.md`, `docs/decisions-log.md` and `AGENTS.md`. What it found aligned - the fee engine, the money and ledger rules, cancel, promos, refusals, the push rule - is not repeated here. Below is every finding it labelled "app is wrong" or "spec is stale", one entry each: what someone sees or what is missing, then file and line, then what a correct fix has to satisfy. The full argument, the spec reference for each item and the list of what was checked and found aligned are in `docs/spec-compliance-review-v1.md`. Where a setting already exists and nothing reads it, the entry says so, because a rule that lives in the database while the app carries its own copy is the shape of the multi-vendor mistake above.

### Agreed features that were never built

- [ ] **1. Scheduled orders.**
  Nothing: checkout offers ASAP only, `place_order` writes `release_at = now()` with a comment that scheduled orders are not built (`supabase/migrations/0119_auto_accept_parts_without_preparation.sql:288`), and `orders.scheduled_for` is never written. The four `scheduled_*` settings and `pickup_hold_min` are seeded and on the admin screen (`web/src/features/settings/domain/setting-definitions.ts:80-84`) and no code reads any of them.
  A correct fix has to take a time at checkout, hold the order until its lead time, and start the vendor alert and dispatch from the release time, all from the settings that already exist.

- [ ] **2. Items sold by weight.**
  The customer catalog silently drops every sold-by-weight item (`packages/catalog/lib/src/data/catalog_mapper.dart:85`), and if one reaches checkout the server refuses the whole order (`place_order:weight_item_not_supported`, `supabase/migrations/0119_auto_accept_parts_without_preparation.sql:144`). It bites hardest on the market and supermarket vendor types.
  A correct fix has to show the vendor's weight options, carry the ordered weight, and let the shop confirm the final weight and price before delivery. The schema is already in (task 0.26 done).

- [ ] **3. An item runs out after the order.**
  Missing entirely. `unavailable_item_cancel_min` is seeded and on the admin screen (`supabase/migrations/0010_settings.sql:65`, `0049_admin_settings.sql:57`) and nothing reads it; `order_items.cancelled_at` is only ever set by a whole-order cancel (`0120_cancel_window_survives_auto_accept.sql:106`), so there is no path for one line being gone while the rest continues, and no push for it.
  A correct fix has to cancel that one line after the setting's minutes, keep the rest of the order moving and push the change. Today the vendor can only mark the item unavailable for future orders or have admin cancel everything.

- [ ] **4. A pickup nobody collects.**
  Missing. `pickup_hold_min` is seeded and on the admin screen and has no reader; the pickup flow has no not-collected step (`supabase/migrations/0005_status.sql:48-54`); no sweeper runs. A ready pickup that nobody collects stays open forever and never counts toward the refusal flag.
  A correct fix has to add the step, a job that marks it after the setting's minutes, and the refusal count. It is a delegated spec pick rather than Ali's own words, so it is the softest of the four.

### Departures: built, but not as the spec has it

- [ ] **5. The app ignores one of its own feature flags.**
  `multi_vendor_cart_enabled` is off in the database, and the app hardcodes one vendor per cart anyway: `packages/catalog/lib/src/presentation/vendor_view_model.dart:167-176` treats a second vendor as "ask to wipe the cart" whatever the setting says (dialog at `vendor_screen.dart:119-139`). Pickup is the same: `packages/cart/lib/src/presentation/cart_view_model.dart:139-141` hardcodes single-vendor pickup instead of reading `pickup_multi_vendor_enabled`.
  A correct fix has to read both settings and follow them. 0158's comment promises Ali can switch multi-vendor back on from the dashboard with no code change, and that is not true today; AGENTS.md Rule 5 is the rule it breaks.

  Half fixed. The multi-vendor half is done and the flag is on again: 0160 turned `multi_vendor_cart_enabled` back to true, the wipe-cart dialog and the one-vendor `keepVendor` rule are gone from the code, `packages/cart/lib/src/domain/reorder_limits.dart` reads the flag and `max_vendors_per_cart` at start (`app/lib/features/customer/reorder_limits.dart`), and `place_order` still refuses a fourth vendor. Pickup is still not read: `packages/cart/lib/src/presentation/cart_view_model.dart:149-150` answers `parts.length <= 1 && ...` and never asks `pickup_multi_vendor_enabled`, so turning that setting on in the dashboard changes nothing a customer sees. That is the half still breaking Rule 5.

- [ ] **6. A vendor's own rider cannot see the vendor's orders.**
  `rider_pool` refuses a vendor-linked rider outright (`supabase/migrations/0109_rider_claim_pool.sql:130` and `:177`, `rider_order:vendor_rider`) and `rider_card_json` serves platform-rider parts only (`0084_rider_order_functions.sql:72`). The vendor dashboard moves the order instead (`web/src/features/orders/domain/order-card.ts:77-81`), so the food does arrive, but the rider account the spec says uses the same app sees nothing.
  A correct fix has to give a linked rider their vendor's orders in the same rider screens, with no platform money. tasks.md 4.4 is still unticked, so this is known-not-built rather than a decision.

- [ ] **7. Rider locations are never written, so "nearest first" is not in effect.**
  No insert or upsert into `rider_locations` exists in any migration, function, app or worker, and `rider_location_interval_s` (`supabase/migrations/0010_settings.sql:77`) has no reader. `rider_pool` sorts by distance nulls last (`0109_rider_claim_pool.sql:139-141`, joined at `:59`), so every distance is null, the list falls back to ready time and every card shows no distance.
  A correct fix has to write one row per rider while online in a shift, at the setting's interval, so the ordering the spec names actually applies.

  Built, 15 Dec 2026, in 0176 (`rider_report_location`) and 0177 (the board's riders figure). The rider app asks the device for one position per interval and reports it while the rider is online, and `rider_pool` sorts by a distance that now exists: nothing in its ordering changed, the rows arrived. Ali set the interval on 15 Dec 2026 (delegated): 30 seconds, seeded in 0176, so the writer runs and the chain is live. It stays a setting, clamped to 5 to 300, so he can change it on the Settings screen with no release. The one thing that was open here is closed: shifts are built (0188) and online requires an open shift, so a rider who has tapped Online is on a shift and a position is only written inside one. Ticked when a real ride has sorted a real pool.

- [ ] **8. Status steps are hardcoded in the vendor dashboard and the rider app.**
  The customer app is right: it renders the flow the server returns (`packages/orders/lib/src/domain/order_tracking.dart:57-143`). The vendor dashboard maps codes onto four fixed columns (`web/src/features/orders/domain/order-card.ts:43-62`, grouped at `presentation/useOrdersBoard.ts:183`, columns at `presentation/components/OrdersBoardView.tsx:20-35`), and the rider app keeps the ladder in a Dart map (`packages/rider/lib/src/domain/rider_order_actions.dart:12-23`, labels in `packages/rider/lib/src/presentation/rider_step_pill.dart`).
  A correct fix has to read the steps from the config the server already sends, so a new step needs no rebuild, which is what Ali asked for.

- [ ] **9. Nothing tells the customer the fee is higher because the address is far.**
  The server prices it and `quote_cart` returns `out_of_range` (`supabase/migrations/0079_quote_cart.sql:117`), and the app reads it into a getter no screen uses (`packages/cart/lib/src/presentation/cart_quote_reader.dart:61`, field at `packages/orders/lib/src/domain/cart_quote.dart:26`). The spec's default is stale too: it says double the fee (`docs/spec-v3.1.md:94`) where the later delegated rule is per-distance by default (`docs/rules-v1.md:25`, `supabase/migrations/0013_fee_engine.sql:39`).
  A correct fix has to show the higher fee before the customer orders, and the spec line has to say which rule is the default. Latent today: `delivery_range_km` has no value (Q3 deferred), so nothing is out of range yet and this becomes visible the day Ali sets the range.

  Corrected here, because this entry overstated it in one direction and understated the code in another. The amount is shown: the delivery figure on the cart is `quote_cart`'s `delivery_fee`, which is `calc_delivery_fee`'s total and therefore already carries the out-of-range extra (`supabase/migrations/0167_quote_cart_lines.sql:145-156`), so a customer on a far address sees the higher fee and is never refused. What is missing is the disclosure: no line says the fee is higher for the distance, which is what the spec's "the customer is told it costs more" asks for. The spec line on the default rule is fixed in this pass.

- [x] **10. Checkout promises "5 minutes" as a fixed string.**
  `freeCancelNote` says "Free cancel for 5 minutes, or until the vendor accepts." (`packages/cart/lib/l10n/cart_localizations_en.dart:55-56`, Arabic twin beside it) while the window is the `cancel_window_min` setting (`supabase/migrations/0010_settings.sql:70`) and the tracking screen does read the real value (`packages/orders/lib/src/domain/order_tracking.dart:186`). The checkout line also does not mention the scheduled cutoff that will apply once scheduled orders exist.
  A correct fix has to render the setting in both languages and cover the scheduled case. Rule 2 and Rule 5 are the rules it breaks.
  RESOLVED 27 Dec 2026 (0363), differently from what this entry expected: the window itself is gone, so there is no setting left for the copy to disagree with. Both sentences are deleted and the cart says one thing for every order, "Free cancel until the shop accepts your order", which is the server's rule (`cancel_order` refuses with `cancel_order:vendor_accepted`). The scheduled case it asked for is covered by the same sentence, because a scheduled order the shop has not seen stays cancellable.

- [x] **11. The estimate line never appears.**
  Q-J defines "about X min" as preparation plus travel time, and `eta_speed_kmh` is seeded (`supabase/migrations/0010_settings.sql:78`) with no reader, so no ETA is ever computed and the tracking screen drops the line (`packages/orders/lib/src/domain/order_tracking.dart:174-180`). A tasks-level miss rather than a spec breach: it is not in spec v3.1 itself.
  A correct fix has to compute the estimate on the server and send it, so the screen has something to show.

  Done, 16 Dec 2026, in `0220`: `order_estimate` computes preparation plus travel from `eta_speed_kmh` and `distance_factor` - the same straight line and the same factor the fee already uses - and renders "about X min" in both languages. The tracking screen prints the server's sentence, and still draws no line at all when there is nothing to estimate (no speed setting, no pin, no bag still moving). `eta_speed_kmh` comes off the not-live list and the dashboard stops marking it as not live. Learning travel times from delivered orders is still open, and still needs the orders (`docs/map-future-work-v1.md`).

- [ ] **12. The cart adds up the total itself.**
  The checkout total is assembled in the app as items + delivery - discount (`packages/cart/lib/src/presentation/cart_view_model.dart:181-182`), and when no quote is in hand the delivery fee falls back to the vendor card's base fee (`:167-172`), which is only the true fee in flat mode. Every input comes from the server, so this is not the Fast defect, but it breaks the rule written in this file under the Fast study: the screen renders the server's figure and does no arithmetic of its own.
  A correct fix has to show the server's total, and treat a missing quote as "no total yet" rather than substituting a fee.

- [x] **13. The rider push count in the spec is stale.**
  `docs/spec-v3.1.md:80` says every step change pushes. Ali decided on 8 Dec exactly two rider pushes (assigned, and food ready), built in `supabase/migrations/0149_rider_hears_the_two_steps.sql:1-25`, with one deliberate third case for a second bag (0133). Customer pushes are still one per status change (`0047_push_notifications.sql:58-78`).
  A correct fix is a spec edit, no code. Done: the spec's rider section now states the two rider pushes and the second bag.

- [ ] **14. Docs drift: the spec and tasks.md no longer match the build.**
  The 9 Dec decisions (one vendor per cart, test vendors hidden) live only in migration comments (0158, 0159), not in `docs/spec-v3.1.md` or `docs/decisions-log.md`, which AGENTS.md requires. `tasks.md` is stale across the board: 1.10, 1.11, 2.4, 3.x, 4.2 and 4.3 are built and still unticked, and 5.16 still asks for a countdown ring the spec removed twice. `docs/spec-v3.1.md:3` still says "No code has been written."
  A correct fix is three doc edits, no code.

Done for the customer side, and half done for the rest. `tasks.md` now states a state for every Milestone 0, 1 and 5 task with the file or function behind it, and its header no longer says there is no code; the rider, vendor and admin milestones are marked not assessed and keep their boxes until their own review lands. `docs/spec-v3.1.md` no longer says no code was written, and it records the 9 Dec decisions and the multi-vendor flag as they stand. What is still open here: `docs/decisions-log.md` has no row for 0158 or 0160, and the rider, vendor and admin rows of `tasks.md` are untouched.

- [x] **15. The rider's deliver-to card no longer shows the floor, the flat, the landmark or the customer's note.**
  The server still sends the four parts of the door the customer typed at checkout (`supabase/migrations/0157_rider_card_address_details.sql:44-47`, stored on the order by `0156_address_details.sql`), and `RiderOrder` still parses them (`packages/rider/lib/src/domain/rider_order.dart:84-87`, fields at `:141-144`). Nothing draws them: #582 replaced the customer section, and `CustomerSection` in `packages/rider/lib/src/presentation/rider_order_sections.dart:118-152` prints the name, the number and `addressLine` and stops there. A rider heading to a flat sees the street and the building but not the floor or the apartment, the landmark beside it or the customer's own note for the door. The two labels it used went with the line: in #581 they were `riderAddressFloor` ("Floor {value}", "الدور {value}") and `riderAddressApartment` ("Flat {value}", "شقة {value}"), and neither key is in either ARB now.
  A correct fix is the door back on that card the way #581 had it: one line with the floor and the flat under their two labels and the landmark in the customer's own words ("Floor 3 · Flat 7 · next to the pharmacy"), and the customer's note in its own box under it, set apart so a rider reads it as something the customer wrote. The two keys go back in both ARBs and the goldens are regenerated.
  Not part of it: #580's pre-pickup masking. Ali decided on 10 Dec that the customer's number stays visible before pickup, so that state is settled and this entry does not reopen it.
  Built: `DoorDetails` (`packages/rider/lib/src/presentation/rider_door_details.dart`) draws the floor, the flat, the landmark and the note under the address line, and the card says in words when the address has no pin.

### Needs Ali (unanswered, not wrong)

- **When dispatch starts: at acceptance or at ready.** The spec and rules say dispatch starts when the vendor accepts a part that needs preparation (`docs/spec-v3.1.md:70-71`, `docs/rules-v1.md:45`). The build sends a prepared part to riders only when it is ready (`0102_ready_part_waiting_for_rider.sql`, kept for prepared parts by `0121_dispatch_no_prep_at_placement.sql`), while a no-prep part does reach riders at placement. It is a builder pick recorded in `docs/decisions-log.md` (the 0119 to 0123 rows) and never answered, and it moves the customer's estimate. One question for Ali: rider sent at acceptance, or at ready.
- **Whether `rider_max_active_claims` stays at 1.** `rider_claim` refuses a second order while a rider holds one, because the setting defaults to 1 (`0109_rider_claim_pool.sql:264-270`). It is a real operating rule, each order being cash in hand, but it is not in the spec and no message from Ali was found behind it. It is a setting, so he can raise it; with 5 riders it caps how many orders can be in flight.

## To report to Ali

- [ ] **The measured performance numbers.**
  Measured, not yet told to him:
  - rider orders list: 186ms to 14ms
  - admin orders page: 102ms to 10ms
  - dispatch rider picker: 239ms to 24ms
  - perf check: 40 polls in 112ms, against a 1500ms budget

  Settled by: sending them and hearing whether any screen needs another look.

## Play release blockers

- [ ] **The closed test's tester count and clock.**
  No number here is trustworthy, and this entry is not the place to keep one. It used to say 10 of the 12 testers Play needs were opted in; that was written before 8 Dec 2026, when Ali reported that the twelfth tester opted in at 03:45, and nobody has read the console since. The only source of truth is Play Console: Testing, Closed testing, Testers for the count, and the production access line on the Dashboard for the 14 days. Checked 10 Dec 2026; the count is unverified.
  Settled by: reading those two places and writing the answer here with the date it was read.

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
