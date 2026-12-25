# The rider side and the platform under it, step by step

The picture is `map-rider-platform.svg` (same map, as a PNG: `map-rider-platform.png`).
Both come from `map-rider-platform.json` through `render-map.mjs`. This page is the
reading of that picture, one entry per numbered box.

Scope: the rider app from sign-in to a finished delivery, the platform the three
apps sit on (database rules, the Cloudflare workers, the AI menu reader, the item
library, notifications, the deploys), and money as the layer that runs through
all of it. Ordering and cancelling are drawn by their own maps; where a step here
touches them, the entry says so.

Every call and every rule below is the code at `main`, commit `79efd65`
(25 Dec 2026). Nothing here is a plan or a proposal unless it says so.

## How the map is read, and how it is kept alive

- One **lane per actor**: Rider app, Platform (the server), Money (the ledger),
  Customer, Vendor, Admin. A box's lane is the actor that takes the step.
- A **diamond** is a decision. The question sits beside it, and the box under it,
  labelled with the answer, is what happens when the answer is the one that
  stops the flow. The spine continues downwards for the ordinary answer.
- Each box carries the **call** in monospaced type, the **rule** that decides it,
  and the **file and line** where that rule is written. Arabic is what the person
  actually sees on the phone, taken from the app's own translation files.
- The page is generated, not drawn. A row in `map-rider-platform.json` is a box;
  `node docs/mem0/render-map.mjs --png` lays the whole page out again. Adding a
  step later is adding a row, never re-placing arrows. The layout is a single
  portrait column at 440 px wide, so a phone can show it at fit-width and the
  text stays the size it was written at.

---

## A · Getting on the road

### 1. He signs in with Google or Apple
**Who:** the rider, in the app. **Call:** Supabase Auth sign-in; a `users` row is
written on every sign-in. **Rule:** sign-in in the customer app is Google or
Apple only, and there is no email-and-password sign-in anywhere in `app/` or
`packages/`; adding one is a product decision, not a UI change. Email and
password exists on the two web dashboards and nowhere else.
**Code:** `AGENTS.md:60` · `supabase/migrations/0191_profile_row_on_every_sign_in.sql`

### 2. He asks for driver mode
**Who:** the rider. **Call:** `rpc request_rider_role()`.
**Rule:** writes a `user_roles` row for role `rider` with status `requested`. The
request row and the access-code field are drawn in the app only while the
dashboard switch `rider_self_signup_enabled` is on, and it is off by default, so
on a fresh project nobody can ask from the app until Ali turns it on.
**Code:** `supabase/migrations/0185_rider_lock_order_and_restore_only.sql:29` ·
`supabase/migrations/0205_rider_self_signup_switch.sql:21` · `AGENTS.md:70-74`

### 3. Ali approves him on `/admin/riders/`
**Who:** the admin. **Call:** `rpc admin_decide_rider(user, 'approve', revision)`.
**Rule:** every way into driver mode is the admin's own action: approve a request,
add a rider by email (`money_make_rider`), or make an access code the person
redeems. The decision names the revision the admin had on screen, so a stale
Approve changes nothing (`request_changed`). A code grants the rider role and
nothing else; no code and no screen can grant admin.
**Code:** `supabase/migrations/0186_rider_presence_needs_the_role.sql:84` ·
`docs/schema-v1.md:103` · `AGENTS.md:68-74`

### 4. Decision: is the role approved?
**Rule:** nothing further on this map happens without an approved `rider` role;
every function below checks it for itself, so a screen cannot be the thing that
grants it. A rejected request can be asked again after a day; a revoke is undone
only by an admin restore.
**Code:** `0186:84` · `supabase/migrations/0204_role_codes.sql:119` · `docs/schema-v1.md:24`

### 5. He starts a shift
**Who:** the rider. **Call:** `rpc rider_start_shift()`.
**Rule:** one transaction opens a `shifts` row and sets `riders.is_online`. One
open shift per rider is held by a unique index, not by a screen remembering to
disable a button.
**Code:** `supabase/migrations/0188_rider_shifts.sql:220-246`, index at `:59`

### 6. Decision: is a shift already open?
**Rule:** a second start is told, not handed a second period. The check and the
insert run under a per-rider advisory lock, so two taps queue instead of both
passing the check.
**Code:** `0188:230-237`. Refusal `rider:shift_open` at `0188:235-237`.

### 7. The phone reports his position every 30 seconds
**Who:** the rider app. **Call:** `rpc rider_report_location(lat, lng, accuracy_m, fixed_at)`.
**Rule:** one row per rider, upserted in place, no history. Written only while
`riders.is_online`, which is only true inside a shift. A fix worse than 200 m of
accuracy is dropped, a fix older than three intervals is dropped, and the
interval is a setting clamped to 5..300 seconds (30 today).
**Code:** `supabase/migrations/0176_rider_location_report.sql:96-157`, setting at `:70-74`

### 8. A dropped fix is an answer, not an error
**Call:** the function answers `{stored, reason, interval_s, max_accuracy_m}`.
**Rule:** `offline`, `not_configured`, `bad_point`, `poor_accuracy` and `stale`
are answers, not refusals, because a rider who just tapped Offline or walked
under a bridge has nothing wrong on his screen. Only "not signed in" and "not a
rider" raise.
**Code:** `0176:43-53`, the gates at `:126-146`

---

## B · Taking work

### 9. He opens the pool
**Who:** the rider. **Call:** `rpc rider_pool()`.
**Rule:** the orders with a bag waiting for a rider, nearest branch first, and no
customer name, phone or address on the card. The card carries the cash he would
collect, which is every waiting bag plus the order's one delivery fee unless a
fee row is already written.
**Code:** `supabase/migrations/0109_rider_claim_pool.sql:110-156`, card at `:49-97`,
current body `supabase/migrations/0132_delivered_bag_does_not_hold_the_order.sql:15`

### 10. Decision: is he online, and a platform rider?
**Rule:** online means `riders.is_online`, which requires an open shift. A rider
linked to a shop is refused as another side (`rider_order:vendor_rider`) rather
than called offline, because his orders come from that shop and carry no money
for Ali.
**Code:** `0109:123-131` · `docs/schema-v1.md:95`. Refusal at `0109:126-136`.

### 11. He takes the order
**Call:** `rpc rider_claim(order_id)`.
**Rule:** one order goes to one rider: every waiting bag of it, in one
conditional UPDATE whose predicate is "waiting for a rider". A bag taken a
microsecond earlier matches nothing, the updated count comes up short, and the
claim is refused instead of half-made. The order row is locked first, then the
parts, the same order every other writer uses.
**Code:** `0109:158-255`, the claim itself at `:219-232`, current body `0132:68`

### 12. Decision: is he at his active-claim cap?
**Rule:** the cap is the setting `rider_max_active_claims`, default 1, counted in
orders so a two-bag order is one claim. It is checked under a per-rider advisory
lock taken before any row lock, so two claims landing together cannot spend it
twice.
**Code:** `0109:182-201`, count at `0109:102-108`. Refusal `rider_order:too_many_active` at `0109:199-201`.

### 13. The assignment is recorded, and he is told
**Call:** an accepted `dispatch_offers` row per bag, an `audit_log` row, and a
touch of `orders.updated_at`; the trigger `order_parts_rider_assigned_push` fires
on `rider_id` going from null to a rider.
**Rule:** a push exists only because an order changed state, and it carries a
string key, never a sentence: the phone says **"فيه طلب جديد عليك"** in its own
language. A bag joining an order he already carries is not a new assignment, so
that case is skipped here and covered by its own push.
**Code:** `0109:235-249` · `supabase/migrations/0149_rider_hears_the_two_steps.sql:34-54` ·
`packages/notifications/lib/l10n/notifications_ar.arb:17` · `AGENTS.md:85`

### 14. He reads his cards
**Call:** `rpc rider_orders()` → `rider_card_json(part)`.
**Rule:** the card is the only place customer data leaves for a rider, and the
rider filter lives inside the function: the part must be assigned to the caller,
so a part that is not his answers null exactly like a part that does not exist.
Cash on the card is items minus both discounts and never the fee; the fee is its
own field, collected once for the order by whichever bag is delivered first.
**Code:** `supabase/migrations/0084_rider_order_functions.sql:32-101`, cash at `:19-27`
and `:49-53`

---

## C · Shop, road, door

### 15. The shop marks the bag ready
**Who:** the vendor. **Call:** an `order_events` insert with status `ready`,
applied by the trigger `apply_order_event()`.
**Rule:** the step's own row in `status_steps` decides who may set it
(`set_by_roles`) and a terminal part cannot move; the order's derived status
follows its parts. The rider hears **"الأكل جاهز للاستلام"**.
**Code:** `supabase/migrations/0026_status_event_guards.sql:47-87`, steps seeded in
`supabase/migrations/0005_status.sql:29-38`, rider push at `0149:56-70`

### 16. He swipes "استلمت من الفرع"
**Call:** `rpc rider_order_action(part_id, 'picked_up')`.
**Rule:** only `ready → picked_up`. An unknown part and someone else's part answer
alike, so ids cannot be probed; the call inserts exactly one `order_events` row
and writes nothing else.
**Code:** `0084:103-143`, the step map at `:127-134` · `packages/rider/lib/l10n/rider_ar.arb:265`

### 17. He swipes "أنا في الطريق"
**Call:** `rpc rider_order_action(part_id, 'on_the_way')`.
**Rule:** only `picked_up → on_the_way`. The customer's tracking line moves with
it, from "الطيار استلمه" to "في الطريق", and the customer's push carries the key,
not the words.
**Code:** `0084:127-131` · `packages/orders/lib/l10n/orders_ar.arb:65,96`

### 18. He hands it back before pickup
**Call:** `rpc rider_drop_order(part_id)`.
**Rule:** every open platform bag he holds on the order goes back to the pool in
one statement, the accepted offer row is marked declined so the dispatch clocks
stop counting an assignment that did not happen, and no money, status, event or
notification is written. It is order-scoped on purpose: dropping one bag of a
two-bag order would leave the other bag on a rider for an order nobody can claim.
**Code:** `supabase/migrations/0155_rider_drop_order.sql:67-172`, order-scoped at `:30-34`,
offers at `:146-148`

### 19. Decision: is he past the point of no return?
**Rule:** refused once any bag he holds is `picked_up` or later, or once the order
has any ledger row at all. After pickup the cash is in his hand, so that stays a
support call, not a drop. This is Ali's line, written in the migration header.
**Code:** `0155:117-124`, the rule quoted at `0155:9-11`. Refusal `rider_order:after_pickup`.

### 20. The customer refuses at the door
**Who:** the rider, or the admin on the board, or the vendor at a pickup counter.
**Call:** `rpc order_part_outcome(part_id, 'refused', reason_code)`.
**Rule:** one door for all four actors. The part must be at `picked_up` or
`on_the_way` (at the counter for a pickup part), the reason's `actors` list
decides who may say it, and a part holds one live outcome. Nine reasons plus
theft exist as rows with Arabic names; the rider's button says **"العميل رفض الطلب"** (`rider_ar.arb:500`).
**Code:** `supabase/migrations/0214_refusal_outcome_function.sql:11-173`, checks at
`:57-91` · reasons `supabase/migrations/0212_refusal_codes_and_payers.sql:64-84`

### 21. Decision: has someone already recorded it?
**Rule:** a second actor is told, never allowed to overwrite the first decision.
Fire-once is the partial unique index on `part_outcomes` plus
`ledger_entries.outcome_id`, not an inference over which ledger rows happen to
exist.
**Code:** `0214:79-82` · `0212:24-30`. Refusal `outcome:already_recorded` at `0214:80-82`.

---

## D · What the delivery writes

### 22. The refusal writes its money
**Call:** the `part_outcomes` trigger fires `record_refusal_ledger(part, actor,
payer_fee, payer_food, payer_returnable, outcome_id)`.
**Rule:** the fee's payer comes from the payer map, defaulting to the customer.
Non-returnable food is owed by the customer and the shop is paid in full;
returnable food goes back to the shop and nobody owes it unless a rule says so.
The rider still earns the trip unless the map names him the payer of the food
(theft). The platform's own share of a cost it bears is written negative, so the
books balance.
**Code:** `supabase/migrations/0227_refusal_writer_needs_a_part_at_the_door.sql:31-235`,
payer map `0212:218-229`, food split `0212:237-246`, rider earning at `0227:133-149`

### 23. Only a refusal at the door is a fact
**Rule:** the writer makes the state check itself, before it writes anything: a
delivery part must be at `picked_up` or `on_the_way`, a pickup part at
`ready_for_pickup`. Without it, a part still at `placed` writes the fee, its
commission and the food both ways for a bag that never left the shop: 105.00 owed
by the customer and 80.00 credited to the shop, which still holds the food.
**Code:** `0227:1-29`, the check at `:81-85`

### 24. He swipes "سلّمت الطلب"
**Call:** `rpc rider_order_action(part_id, 'delivered')`.
**Rule:** only `on_the_way → delivered`. Proof of delivery today is this swipe and
the status event it writes: nothing in `packages/rider` takes a photo, a code or
a signature, and nothing server-side asks for one. That is a gap worth knowing,
not a defect being described.
**Code:** `0084:124-141` · `packages/rider/lib/l10n/rider_ar.arb:489`

### 25. The ledger writes itself
**Call:** the trigger `order_events_write_ledger` fires
`record_delivery_ledger(order, actor)` in the same transaction as the event, so
if the ledger fails the delivery does not happen.
**Rule:** per delivered platform part: the shop is owed its food total minus what
it funded itself; the rider owes the cash he collected; and once per order, the
platform's commission and the rider's earning.
**Code:** `supabase/migrations/0060_delivery_ledger_trigger.sql:25-63` ·
`supabase/migrations/0105_rider_split_from_settings.sql:7-105`

### 26. The split, in piasters
**Call:** `calc_commission(fee, pct)` rounds half up; the rider's earning is the
fee minus that commission.
**Rule:** on a 25.00 delivery at 25%, the platform keeps 6.25 and the rider earns
18.75. The rate is the order's settings snapshot taken at checkout, never a
vendor's override, so a shop's deal cannot move the rider's pay. The fee itself is
charged once per order, by whichever part is delivered first.
**Code:** `supabase/migrations/0013_fee_engine.sql:124-133`, fee engine at `:26` ·
`0105:68-80` · snapshot written at `supabase/migrations/0045_pickup.sql:202`

### 27. Decision: is the fee already ledgered on this order?
**Rule:** the fee, its commission and the rider's earning are written once per
order. A second delivered bag adds its food and its cash, and no second earning.
**Code:** `0105:27,58-68`, `order_fee_ledgered` at `0213:77-80`. If yes, the cash
for this bag is items minus discounts with no fee added (`0105:58-61`).

---

## E · Closing the day

### 28. He ends the shift
**Call:** `rpc rider_end_shift()`.
**Rule:** closes the period and takes him offline in one transaction. Refused
while a delivery he holds is unfinished. Deliberately **not** refused for
unsettled cash: the period is what the cash is handed over against, and refusing
the end would leave a rider who owes money unable to stop working.
**Code:** `0188:253-277`, the decision written out at `0188:36-48`

### 29. Decision: is a delivery still open?
**Rule:** `rider_has_active_part` counts the open parts he holds, and a held bag
is not work he can do, so a held bag does not trap him. The same refusal comes
from going offline.
**Code:** `0188:263-265` · `supabase/migrations/0314_a_held_bag_does_not_trap_the_rider.sql:41`.
Refusal `rider:active_part`.

### 30. The shift's own figures
**Call:** `shift_money(shift)` → `orders, collected, earned, net`.
**Rule:** the one place a period's arithmetic is written: the deliveries it
finished and the money the ledger wrote inside it. The rider's card, the admin's
list and the settle door all read this one function, so they cannot disagree
about the same day.
**Code:** `supabase/migrations/0323_shift_money_reads_one_shift.sql:24-41`, sums at
`supabase/migrations/0187_rider_money_window.sql:15-29`

### 31. Ali opens the settlements list
**Call:** `rpc admin_settlement_accounts('rider')`.
**Rule:** riders with no vendor only, because an own-rider shop carries no money
for Ali. Each row offers the newest **closed** shift that has no settlement yet;
a running period is never offered because its figures still move.
**Code:** `supabase/migrations/0324_settlement_accounts_reads_figures_once.sql:21-74`,
offered shift at `:36-42`

### 32. He settles that shift
**Call:** `rpc admin_settle_shift(shift_id, method, note)`.
**Rule:** the amount is the shift's own net, computed on the server; the screen
names a shift and never a figure. A positive net is cash handed in; a negative
one is a payout to a rider the company owes, with the method (`cash` or `wallet`)
on the row. One settlement per shift is held by a unique index, and the money and
its audit row are written in the same call.
**Code:** `supabase/migrations/0322_a_settlement_closes_a_shift.sql:90-147`, index at
`:58`, directions at `:116-132`, audit at `:133-139`

### 33. Decision: is it settleable now?
**Rule:** a running period's figures still move (`shift_open`), a settled shift
has its row (`shift_settled`), and a period that came to zero has nothing to
settle (`nothing_to_settle`). The balance check and the insert run under the
account's advisory key, shared with hand-ins and payouts, so the three doors
queue instead of all passing the same balance.
**Code:** `0322:105-114`

### 34. He reads his money
**Call:** `rpc rider_statement(limit, before)`, which reads
`rider_money_window(rider, from, to)`.
**Rule:** one balance, the sum of his ledger rows: cash he collected is plus, his
earning is minus, and a settlement walks it back to zero. It is the only money
figure the app may read; cash in hand is revoked from every client.
**Code:** `0187:15-114` · `supabase/migrations/0097_rider_cash_held.sql:50-57` ·
`packages/rider/lib/src/data/supabase_rider_statement.dart:9-12` ·
`docs/rider-money-model-v1.md:14-30`

### 35. Two older doors still stand
**Call:** `admin_settle(...)` and `admin_payout(...)`.
**Rule:** they settle the whole balance rather than one shift: a rider who owes
from three periods, an adjustment, a vendor payout. The shift door was added on
top of them, not instead of them, and both directions stay append-only: a
correction is a new row.
**Code:** `supabase/migrations/0145_admin_money_audit.sql:14,41` · `0322:1-50`

---

## F · The platform underneath

### 36. Every table is guarded, every total is server-side
**Rule:** Row Level Security on every table, written and tested before any client
reads it. The app never trusts the client: totals, fees, promos, dispatch and
ledger entries are computed on the server. Money is integer piasters, never
floats, and the ledger is append-only.
**Code:** `AGENTS.md:107-108` · `supabase/migrations/0008_ledger.sql:4-22`

### 37. Migrations reach test, never production by themselves
**Call:** `tools/apply_migrations_supabase.sh` through GitHub Actions.
**Rule:** a push to main applies to the test project and a nightly run re-applies
and re-checks it; production is a hand-run workflow only, with a drift guard (a
file that changed after it was applied stops the run) and a Postgres advisory
lock for the whole run. Staging and production are separate projects.
**Code:** `.github/workflows/production-migrate.yml:1-17` · `db-nightly.yml:1-10` ·
`AGENTS.md:113`

### 38. A nightly dump leaves for Cloudflare R2
**Call:** the `db-backup` workflow writes `db/marketak-<date>.dump.gz`, reads the
object back and compares its sha256 with the local file.
**Rule:** Supabase Free has no automatic backups and this database holds the cash
ledger, so a dump that cannot be read back is a failed run, not a quiet one.
**Code:** `.github/workflows/db-backup.yml:1-16` · `AGENTS.md:111`

### 39. The photo service, on Cloudflare
**Call:** `POST /photos` on `marketak-menu-photos`, a Worker holding an R2 bucket
(`MENU_PHOTOS`) and a service binding to the menu worker (`MENU_AI`).
**Rule:** the dashboard is a static site and cannot hold a key or an R2 secret, so
the worker checks the vendor's own Supabase token, keeps the photo in R2 and asks
the menu worker for a draft. It publishes nothing: approval is still a row only
an admin approves.
**Code:** `workers/menu-photos/README.md:6-9` · `workers/menu-photos/wrangler.toml:5-34`

### 40. The AI menu reader
**Call:** the `MENU_AI` service binding to `marketak-menu-ai`, a Worker with a
Workers AI binding and `workers_dev = false`.
**Rule:** in production the reader has no public address at all: the only way in
is the photo gateway's binding, which never leaves Cloudflare. A vendor's daily
neuron budget is a variable, not code, because the account's free allowance is
shared and a hardcoded number would be a business value in the wrong place.
**Code:** `workers/menu-ai/wrangler.toml:1-12` · `workers/menu-photos/wrangler.toml:16-23`

### 41. The item library a vendor copies from
**Call:** `rpc library_browse(...)` and `rpc library_add_to_menu(...)`.
**Rule:** 95,249 products on 41 shelves, with no shop, no stock and no price until
a vendor adds one at his own price. No product enters the library without a
shelf, and no client writes it: the only writer is the import, on the service
role.
**Code:** `supabase/migrations/0325_the_item_library.sql:1-10` · `0329:44` ·
`0331:34` · `0327:38`

### 42. A status change reaches the phone
**Call:** a `notifications` row → `dispatch_notification` (pg_net) → the
`send-push` edge function → FCM.
**Rule:** the row carries a status code and a string key, never a sentence; the
phone renders its own language, closed or open. A row that is not `pending` is
skipped, so a repeated call cannot push twice, and a token FCM says is dead is
removed.
**Code:** `supabase/migrations/0047_push_notifications.sql:50-111` ·
`supabase/functions/send-push/README.md:1-12`

### 43. Maps and dashboards
**Call:** `marketak-map-tiles` serves one PMTiles file out of R2 by range request;
`marketak-dashboard` is a static export on Cloudflare Pages.
**Rule:** the map is one file read in ranges, not a tile server, and the
dashboards are static, so no server sits between a dashboard and the database.
**Code:** `workers/map-tiles/README.md:1-6` · `.github/workflows/web-deploy.yml:1-8`

---

## What is not built, on purpose

These are parked decisions, not missing code. A map that hides them would be the
kind of picture that reads as finished when it is not.

- **Card payments, and a wallet.** v1 is cash on delivery only, and there is no
  in-app wallet and no withdrawal rail: `wallet` on a settlement row is a method
  the admin records, not an account we run. `docs/rider-money-model-v1.md` says
  what happens on the day card arrives: `cash_collected` stops being written and
  every delivered order leaves a negative balance that `admin_payout` clears.
- **A flat rider fee per delivery.** Discussed and deferred; rider pay is still a
  percentage remainder of the order's delivery fee (`docs/rider-money-model-v1.md`).
- **Proof of delivery.** No photo, code or signature is captured at the door
  (step 24).
- **Rider position history.** One row per rider, latest only, by design.
- **The settlement's method on any screen.** It is on the `settlements` row and on
  no screen (`docs/rider-money-model-v1.md`, "Not built yet").
- **Vendor commission on food.** `vendors.commission_pct_override` is stored and
  financially inert; it is reserved, not used.
- **Home kitchens and the Mart.** Planned only (`docs/plan-mart-home-kitchen-and-chat-v2.md`).

## Where this page lives

- `docs/mem0/map-rider-platform.json` — the rows: lanes, steps, decisions, calls,
  rules and refs. This is the file to edit.
- `docs/mem0/render-map.mjs` — the layout: reads the JSON, writes the SVG, and
  with `--png` renders the PNG beside it (`--scale` changes the raster size).
- `docs/mem0/map-rider-platform.svg`, `.png` — the two rendered pictures.
- This page — the same steps in prose, in the same order and with the same numbers.
