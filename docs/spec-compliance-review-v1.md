# Marketak spec compliance review, version 1

**Read in ten seconds:** the core of the ordering path is faithful to the spec. The fee engine, cancel rules, promo engine, ledger, refusal flag and hold, and the seven-step status design are built as agreed, and the server prices everything. The gaps are four agreed features that were never built (scheduled orders, weight items, the item-runs-out flow, the pickup no-show) plus one setting the app does not read, which is the shape of today's mistake: `multi_vendor_cart_enabled` is off in the database and the app hardcodes one vendor per cart anyway.

Review of `ahmed-m-elgammal/delivery` at `ddf2c5816d925bed859fdabe271b2b50f12ea153`, read only: no code was changed. Checked against `docs/spec-v3.1.md`, `docs/rules-v1.md`, `docs/schema-v1.md`, `docs/decisions-log.md`, `docs/open-items.md`, `AGENTS.md` and `tasks.md`. Where those documents disagree with each other, the later dated decision is treated as the intent and the item says so.

Labels used: **app is wrong**, **spec is stale**, **unclear**.

## Status since this review

The findings below are a snapshot at `ddf2c581` and the text is left as it was written, so nothing reads as a moving target. This table says which of them the code has since closed, so nobody spends a day on one twice.

| Item | State now |
| --- | --- |
| A1 scheduled orders | Still not built. `docs/open-items.md`, "Scheduled orders". |
| A2 items sold by weight | Still not built. The catalog still drops them and the server still refuses one. |
| A3 an item runs out after the order | Still not built. `unavailable_item_cancel_min` still has no reader. |
| A4 a pickup nobody collects | Still not built. `pickup_hold_min` still has no reader. |
| B1 multi-vendor carts | Half closed. `0160` turned the flag back on and the app now follows it for multi-vendor carts and for re-order. `pickup_multi_vendor_enabled` is still not read; the entry in `docs/open-items.md` says where. |
| B5 out of range | The spec half is fixed in this pass: `docs/spec-v3.1.md` now says per-distance is the default. The app half was overstated here: the higher fee is in the figure the cart shows, because that figure is `quote_cart`'s total. What is still missing is the line that says why it is higher. |
| B7 rider push count | Spec half fixed: `docs/spec-v3.1.md` now says a status change pushes to the customer, and the rider side has its own document. |
| B9 "5 minutes" as a fixed string | Still open. `freeCancelNote` is still a literal in both ARBs. |
| B10 the estimate line | Still open. Nothing computes an ETA and `eta_speed_kmh` has no reader. |
| B11 the cart adds up the total itself | Still open, unchanged. |
| C1 the 9 Dec decisions | Fixed in `docs/spec-v3.1.md`, which now records the multi-vendor flag as on. `docs/decisions-log.md` still has no row for it. |
| C2 `tasks.md` stale | Fixed for Milestones 0, 1 and 5. The rider, vendor and admin milestones say they are not assessed and keep their boxes. |
| C3 "No code has been written" | Fixed. |
| B2, B3, B4, B6, B8, and the "Needs Ali" pair | Not assessed in this pass. They are the rider and dashboard sides, and `docs/open-items.md` carries the two that are open questions for Ali. |

Two things this review did not cover, both closed since: options and add-ons on an item were built (`0164` to `0172`) without the question in `docs/open-items.md` ever being answered, and a customer was never told when the first bag of a multi-vendor order arrived, which `0162` fixed.

## A. Ordering path: agreed features not built (app is wrong)

### A1. Scheduled orders, the one Ali called important

Spec: `docs/spec-v3.1.md:23` (AGREED, same day only, whole-day window) and `:149` (scheduled_for, dispatch start). Rules: `docs/rules-v1.md:72-77` (Q28 to Q33, all dashboard settings).

App: nothing. `place_order` has no schedule parameter and writes `release_at = now()` with the comment that scheduled orders are "not built" (`supabase/migrations/0119_auto_accept_parts_without_preparation.sql:288`). The `orders.scheduled_for` column and its index exist (`0006_orders.sql:11`, `0012_indexes.sql:7`) and are never written. Checkout offers ASAP only. The admin dashboard already exposes the four `scheduled_*` settings and `pickup_hold_min` (`web/src/features/settings/domain/setting-definitions.ts:80-84`, labelled "Lead times for orders placed for later" in `web/src/i18n/en-settings.ts:44-45`) and no code reads any of them.

Which side is wrong: the app. The decision is AGREED and was never revisited; only `docs/decisions-log.md:246` records "nothing built".

This item is first because Ali is on record calling scheduled orders important (`docs/spec-v3.1.md:23`).

### A2. Items sold by weight

Spec: `docs/spec-v3.1.md:21` (AGREED: the vendor sets 125 g / 250 g / 500 g / 1 kg options, the shop confirms the final weight, the price is updated before delivery, the customer pays the final price), `:148`, `:151`.

App: the customer catalog silently drops every sold-by-weight item (`packages/catalog/lib/src/data/catalog_mapper.dart:85`), and if one reaches checkout the server refuses the whole order with `place_order:weight_item_not_supported` (`supabase/migrations/0119_auto_accept_parts_without_preparation.sql:144`, user-facing string in `packages/cart/lib/l10n/cart_localizations_en.dart:99-100`). This matters for the market and supermarket vendor types, which are core to the launch.

Which side is wrong: the app. The schema is ready (task 0.26 done), the flow is not.

### A3. Item runs out after the order

Spec: `docs/spec-v3.1.md:51` (AGREED, superseded 3 Dec: the item is cancelled after 3 minutes, no customer decision, the rest of the order continues). Rules: `docs/rules-v1.md:58` (Q22), `:149`.

App: not implemented at all. `unavailable_item_cancel_min` exists as a setting and in the admin screen (`0010_settings.sql:65`, `0049_admin_settings.sql:57`) and nothing reads it. `order_items.cancelled_at` is only ever set by a whole-order cancel (`0120_cancel_window_survives_auto_accept.sql:106`), so there is no path for "this one line is gone, the rest continues", and no push for it.

Which side is wrong: the app. This is the only rule for what happens when a kitchen runs out mid-order, so today the vendor's only options are to mark the item unavailable for future orders or to have admin cancel the whole order.

### A4. Pickup no-show

Rules: `docs/rules-v1.md:82` (Q36: marked not collected after `pickup_hold_min` 60 minutes from ready, counts as a refusal, no ledger entry).

App: `pickup_hold_min` has no reader anywhere, there is no not-collected step in the pickup flow (`0005_status.sql:48-54`), and there is no sweeper. A ready pickup that nobody collects stays open forever and never counts toward the refusal flag.

Which side is wrong: the app (this one is a delegated SPEC PICK rather than an Ali statement, so lower stakes than A1 to A3).

## B. Ordering path: built, but the app departs from the spec

### B1. Multi-vendor carts: spec stale, and the app ignores the flag

Spec: `docs/spec-v3.1.md:45` (multi-vendor behind a feature flag) and `:120` (max 3 or 5, start 3). Schema: `docs/schema-v1.md:116` seeds `multi_vendor_cart_enabled` true.

App: Ali decided one vendor per cart on 9 Dec (Telegram 84150019 point 5) and `supabase/migrations/0158_one_vendor_per_cart.sql` turns the flag off. So the spec text is stale, and that part is fine. The problem is that the app does not read the setting: `packages/catalog/lib/src/presentation/vendor_view_model.dart:167-176` always treats a second vendor as "ask to wipe the cart" (dialog in `vendor_screen.dart:118-139`), whatever `multi_vendor_cart_enabled` says. Same shape for pickup: the app hardcodes single-vendor pickup (`packages/cart/lib/src/presentation/cart_view_model.dart:139-141`) instead of reading `pickup_multi_vendor_enabled`.

Which side is wrong: both, separately. Spec stale on the default; app wrong on the setting. `0158`'s own comment promises Ali can switch multi-vendor back on from the dashboard with no code change, and that is not true today. This is also the shape of today's mistake: a business rule that lives in the database and in the app, with the app's copy winning. It breaks `AGENTS.md:53` (feature flags are settings, never constants).

### B2. A vendor's own rider has no way to see their vendor's orders

Spec: `docs/spec-v3.1.md:63` (AGREED: a vendor's rider is a normal rider account linked to the vendor, orders from a linked vendor go to its linked riders, "the rider uses the same app as any rider").

App: platform riders get `rider_pool` and `rider_card_json`; a vendor-linked rider is actively refused. `rider_pool` raises `rider_order:vendor_rider` (`supabase/migrations/0109_rider_claim_pool.sql:130`), and `rider_card_json` only serves `delivery_mode = 'platform_riders'` parts (`0084_rider_order_functions.sql:72`). The app has no state for it (no vendor-rider exception in `packages/rider/lib/src/domain/rider_pool.dart`). The vendor dashboard covers the own-rider order by letting the vendor set picked up / on the way / delivered (`web/src/features/orders/domain/order-card.ts:77-81`), so the order does move, but the linked rider is a rider account that cannot see anything.

Which side is wrong: the app. `tasks.md:116` (4.4) is still unticked, so it is known-not-built rather than a decision.

### B3. The rider list cannot be "nearest first"

Spec and rules: `docs/rules-v1.md:60` (Q51 AGREED: every online rider sees every order, sorted nearest first); `AGENTS.md:80` (rider location is one row per rider, updated in place while online).

App: nothing ever writes `rider_locations`. No insert or upsert in any migration, function, app or worker; `rider_location_interval_s` (`0010_settings.sql:77`) has no reader. `rider_pool` sorts by distance nulls last (`supabase/migrations/0109_rider_claim_pool.sql:139-141`, joined at `:59`), so with no location rows every distance is null and the list falls back to `ready_at` order, and every pool card shows a null distance.

Which side is wrong: the app. The list exists and works, but the ordering rule the spec names is not in effect.

### B4. Status steps are hardcoded in the vendor dashboard and the rider app

Spec: `docs/spec-v3.1.md:84` (MY PICK Ali accepted: steps live in a configuration table, "so adding a step or a different flow needs no rebuild"); `AGENTS.md:71` (never hardcode the step list as an enum in the app, server or dashboards); `docs/open-items.md:97` says the same for dashboard columns.

App: the customer app is correct, it renders the flow the server returns (`packages/orders/lib/src/domain/order_tracking.dart:57-143`). The vendor dashboard does not: four fixed columns and a hardcoded code map (`web/src/features/orders/domain/order-card.ts:43-62`, grouped into `{new, preparing, ready, out}` at `web/src/features/orders/presentation/useOrdersBoard.ts:183`, column list at `OrdersBoardView.tsx:20-35`). The rider app does not either: the whole ladder is a Dart map (`packages/rider/lib/src/domain/rider_order_actions.dart:12-23`, labels at `rider_order_card.dart:34-36`).

Which side is wrong: the app. Adding a step today needs a dashboard and app rebuild, which is exactly the rebuild Ali asked to avoid.

### B5. Out of range: the customer is never told, and the default rule in the spec is stale

Spec: `docs/spec-v3.1.md:46` and `:93` (AGREED: the customer sees the fee including the higher out-of-range fee, and "the customer is told it costs more"); `:94` says the default is "double the fee", per-distance as the alternative.

App: the server prices it correctly and `quote_cart` returns `out_of_range` (`0079_quote_cart.sql:117`), but the app reads it into a getter nobody uses (`packages/cart/lib/src/presentation/cart_quote_reader.dart:36`, field in `packages/orders/lib/src/domain/cart_quote.dart:25`) and no screen shows a line or message about it. On the rule itself the code follows `docs/rules-v1.md:25` (Q44, later delegated decision: per_distance is the default, doubling is the option, `supabase/migrations/0013_fee_engine.sql:39`), so the spec line is stale.

Which side is wrong: both, separately. Spec stale on which rule is the default; app wrong on the disclosure the customer is promised. Latent today only because `delivery_range_km` has no value (Q3 deferred by Ali), so nothing is currently out of range; it becomes customer-visible the day he sets the range.

### B6. Dispatch starts when the food is ready, not when the vendor accepts

Label: **unclear**, needs Ali.

Spec and rules: `docs/spec-v3.1.md:70-71` and `docs/rules-v1.md:45`, `:143` (Q14 AGREED: dispatch starts when the vendor accepts for orders that need preparation).

App: a prepared part only reaches riders once it is ready (`part_waiting_for_rider` in `0102_ready_part_waiting_for_rider.sql`, kept for prepared parts by `0121_dispatch_no_prep_at_placement.sql`). No-prep parts do reach riders at placement, which matches Q14 for those.

Which side is wrong: neither can be called wrong without Ali. It is recorded as a builder pick flagged for him (`docs/decisions-log.md:283`) and never answered, and it changes the customer's ETA materially. Worth putting to him as one question: rider sent at acceptance, or at ready.

### B7. Rider push count

Label: **spec is stale**.

Spec: `docs/spec-v3.1.md:80` (each step change sends a push). App: Ali decided 8 Dec exactly two rider pushes per order (assigned, and food ready), built in `0149_rider_hears_the_two_steps.sql:1-25`, with one deliberate third case for a second bag (0133). Customer pushes are still one per status change (`0047_push_notifications.sql:60-75`). The spec text is the stale side.

### B8. One open order per rider by default

Label: **unclear**.

App: `rider_claim` refuses a second order while the rider holds one, because `rider_max_active_claims` defaults to 1 (`supabase/migrations/0109_rider_claim_pool.sql:264-270`). That is a real operating rule (each order is cash in hand) but it is not in the spec and no Ali message behind it was found. It is a setting, so Ali can raise it; worth confirming he wants the default at 1, since with 5 riders it caps how many orders are in flight.

### B9. Checkout promises "5 minutes" as a fixed string

Label: **app is wrong** (small).

App: `packages/cart/lib/l10n/cart_localizations_en.dart:55-56` says "Free cancel for 5 minutes, or until the vendor accepts." The window is `cancel_window_min` (`0010_settings.sql:70`) and the tracking screen does use the real value (`order_tracking.dart:186`, `:204-222`), so the checkout line is the only place that hardcodes it, and it also does not mention the scheduled-order cutoff (60 minutes) that will apply once A1 is built. Breaks `AGENTS.md:53` for user-visible copy.

### B10. The estimate line never appears

Label: **app is wrong** (small).

Q-J (`tasks.md:167`, `docs/rules-v1.md:29`) defines "about X min" as preparation plus travel time from `eta_speed_kmh`. No ETA is computed anywhere (`eta_speed_kmh` has no reader), and the tracking screen simply omits the line when the server sends none (`packages/orders/lib/src/domain/order_tracking.dart:174-180`). Not in spec v3.1 itself, so it is a tasks-level miss rather than a spec breach.

### B11. The cart adds up the total itself

Label: **app is wrong** (small, and a judgment call).

App: the checkout total is assembled in the app as items + delivery - discount (`packages/cart/lib/src/presentation/cart_view_model.dart:181-182`). Every input comes from the server, so it is not the Fast defect, but `docs/open-items.md:82` sets the rule as "the screen renders the server's figure and does no arithmetic of its own". Also, when the quote is unavailable the app falls back to the vendor card's base fee (`cart_view_model.dart:168-172`), which is only the true fee in flat mode.

## C. Docs drift (no code change needed, but the repo is now misleading)

- C1. The 9 Dec decisions (one vendor per cart, test vendors hidden) exist only in migration comments (`0158`, `0159`) and not in `docs/spec-v3.1.md` or `docs/decisions-log.md`, which `AGENTS.md:102` requires ("if a decision changes, update the spec in docs"). Anyone reading the spec will believe multi-vendor carts are on by default.
- C2. `tasks.md` is stale across the board: nearly every completed task is still unticked (1.10, 1.11, 2.4, 3.x, 4.2 and 4.3 are built; 0.2 to 0.6 are done in code). `tasks.md:158` (5.16) still asks for a "countdown ring" on the rider offer card, which the spec removed twice.
- C3. `docs/spec-v3.1.md:3` still says "No code has been written."

## D. Checked and aligned

So the gaps above are the real ones:

- Fee engine: flat and per-distance global mode, base plus per-km, additive and compounding with the spec's 37.50 and 39.06 examples, the 25% vendor step, the whole vendor gap beyond `vendor_gap_km`, fee rounding down by default, commission and earnings rounded half up (`0013_fee_engine.sql`).
- Money: commission from the original fee under a delivery promo, rider earning is the fee minus commission, the whole fee written once per order, own-rider and pickup write nothing, the vendor is owed food minus vendor-funded discount only (`0024_ledger_fee_once.sql`, `0105_rider_split_from_settings.sql`).
- Cancel: whole order only, 5 minutes or until the vendor accepts, the system's auto-accept does not eat the window (0120), multi-vendor rule while at least one vendor has not accepted (Q20).
- Promos: one code per order, a vendor promo limited to that vendor, vendor discount first, percent / fixed / free delivery, maximum discount, total use limit, single-use versus reusable, never below zero (`0014_promo_engine.sql`, `0021_promo_fixes.sql`).
- Refusals: 2 refusals in 90 days, flag, order held from the vendor until Ali confirms the call, debt blocks the next order, admin can waive (0016, 0025, 0065).
- Vendor side: busy mode really refuses orders (trigger in `0057_vendor_busy.sql`), sold-out is instant, price edits wait for approval (0031, 0032), an own-rider vendor marks picked up / on the way / delivered, the 2-minute missed-order alert repeats as a setting (0056, 0062).
- Rider side: every online rider sees the pool, no countdowns or offer timers, one claim takes the order and it leaves the list, admin can reassign, dropping is allowed before pickup only (0109, 0155).
- Push: a status change is the only writer of a notification row, so no order moves silently (0047).
- Guards: guests and incomplete profiles cannot order, blocked customers cannot order, cash only, no live map, Google or Apple sign-in only in the app.

Not checked in depth: the admin analytics and reports screens against the day-one report list, the menu import workers, the map and performance work, and the OTA and store pipelines. They sit outside the ordering path this review covers.
