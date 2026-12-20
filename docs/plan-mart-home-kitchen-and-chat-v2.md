# Plan v2: chat, the Mart and its two gaps, then home kitchens

Written 20 December 2026 against `main` at commit `0cb7de8` (229 files in `supabase/migrations`, highest number 0235; 164 files in `supabase/tests`). Nothing below is built. This is a plan and the commit that carries it changes no code.

Every "Marketak has" and "Marketak lacks" claim was read again in the repo at that commit, not carried over from the two earlier documents, and each one names the file and the line. Where an earlier document is wrong or silent, section 2 says so. Where I could not check something, section 8 says so instead of guessing.

**Home kitchens are the last phase, held at your instruction on 20 December 2026 until you have done your own reading on Tablya and apps like it.** The work is written out in full in section 5, in order, so nothing has to be worked out again when you come back to it. Nothing before it depends on it.

**Standing constraint: two projects, and production is only touched on purpose.** You said it, and the repo already works that way. The details are here so no phase can quietly break the rule.

- The test project is `marketak-test`, ref `fvfmxmvfnzqfpfbztpuw` (`supabase/seed/production-vendor-seed.sql:4`, `docs/decisions-log.md:307`). It takes every migration on a push to main, and again every night (`tools/apply_migrations_supabase.sh:4-8`, `.github/workflows/ci.yml`, `.github/workflows/db-nightly.yml`).
- Production takes a migration only from a hand-run of `.github/workflows/production-migrate.yml`, which has no trigger but a person (`:20-24`), has its own secrets (`:17-18`), and refuses a run whose production ref equals the test ref (`:40-42`).
- No file in the repo names a project. The app takes it at build time (`app/lib/main.dart:70-71`, `--dart-define=SUPABASE_URL`) and the dashboards take it from `NEXT_PUBLIC_SUPABASE_URL` (`web/src/lib/supabase.ts:6-7`). Which build points where is decided by the workflow: the Play `.aab` defaults to production and refuses a test build without a deliberate tick (`android-aab.yml:17-26`), the `.apk` lane builds against test (`android-apk.yml:194-195`), the dashboards deploy to test on every push (`web-deploy.yml:71-72`) and to production only by hand or when `PRODUCTION_DEPLOY_ON_MAIN` is true (`web-deploy-production.yml:38`, `:48-49`).
- What is applied where is not in the repo. Each project tracks its own applied files in `public._ci_migrations` (`tools/apply_migrations_supabase.sh:14-18`), so the state of either project has to be read from the project; `.github/workflows/db-state-check.yml` is that check. I did not query either project, so I cannot tell you how far behind production is.
- **How the five phases reach production, decided 20 December: option 1.** Everything is built and proven on `marketak-test`, and production is migrated once, in a single hand-run window, after phase 5 is proven. Section 6 records what that means and what it costs.
- The four real vendors are on both. Production got them from a one-time hand-run seed on 16 December (`supabase/seed/production-vendor-seed.sql:1-16`, `.github/workflows/seed-production-catalog.yml:1-16`): 4 vendors, 28 branch hours, 20 categories, 177 items and 220 variants copied from the test project. One note for the record: the remembered figure is 195 items in the test project, and the seed says 177 were copied on 16 December, so either 18 were added afterwards or the remembered number is stale. The repo cannot settle that one.

---

## 1. The one screen: what to build now, and what waits

| # | Phase | What ships | Needs |
| --- | --- | --- | --- |
| 1 | Hiding your own address | The rule that keeps a hidden shop's address, phones and pin private while the shop itself stays orderable from its link | nothing |
| 2 | Chat | One thread per vendor part, in Postgres beside the order, scrubbed on the way in, closed when the part ends, deleted 48 hours after the order finishes | nothing |
| 3 | The Mart | Your own market shop: an ordinary vendor that only an admin runs, hidden from customers, packaged goods only and saying so, with what you paid recorded and the margin on a card | 1 |
| 4 | Stock | A count on an item and a record of what you bought; the count refuses the order and the item sells itself out at zero | 3 |
| 5 | A missing item | The shop marks a line out, the customer is told, the line leaves the bill 3 minutes later, no substitution | 4 |
| 6 | Home kitchens, held | The type, her privacy, one mom per order, delivery only, scheduled ordering with a 30 minute floor, onboarding, a trust mark | 1, and its own scheduling |

Four builds and the rule that has to ship before the first of them, in the order they can hurt you. Then the home kitchen work as the last thing in the plan.

Why the rule is first and why it is now about the Mart: you asked whether a hidden shop's address is still readable, and it is. Section 4, phase 1 has the three lines that prove it.

---

## 2. What the two earlier documents get wrong or leave out

Most of what they say still holds and I have not repeated it here. These are the places where they are wrong, out of date, or silent about something that matters now.

1. **v1 says the customer app needs nothing for a hidden shop ("Customer app. Nothing to build", `docs/plan-mart-home-kitchen-v1.md`, section 2.1).** True for the screen, and it undercounts where the branch row reaches. Besides the shop page, the branch's phones draw a Call and a WhatsApp button under the cart for any single-vendor cart (`packages/cart/lib/src/presentation/widgets/checkout_help_row.dart:55-67`, numbers carried from the card at `packages/catalog/lib/src/data/catalog_mapper.dart:63-66` and `packages/catalog/lib/src/domain/vendor.dart:106`). Both surfaces go quiet only because an empty field draws nothing, so the test has to prove the fields are empty, not that one page looks right.
2. **Both documents say a branch row holds the address, the phones and the map point (v1 section 2.1, research section 1). Still true**, and one thing they do not mention: `branch_hours` and `branch_closures` are readable by anyone too (`supabase/migrations/0017_rls.sql:88-89`). They carry opening times, not a place, so the rule leaves them alone on purpose.
3. **The research document says there is "no substitution idea anywhere in the schema" and that a line can only disappear when the whole order is cancelled (`docs/research-competitive-gaps.md`, gap 3).** Both still true, and the ground is better than it says: `order_items` already carries `is_unavailable` and `unavailable_at` (`supabase/migrations/0006_orders.sql:80-81`) and nothing writes either one (`supabase/migrations/0069_admin_kpi_operations.sql:36` says so in words). The missing-item flow is two dead columns and one missing action, not a new table.
4. **New, and it decides the chat deletion clock: "the order finished" cannot be read from `orders.derived_status`.** `derive_order_status` answers `'delivered'` only when every part is delivered and `'cancelled'` only when every part was cancelled or rejected; an order with one delivered part and one rejected part falls through and returns `'placed'` (`supabase/migrations/0016_status_and_refusal_triggers.sql:19-35`). The 48 hours have to be computed from the parts and their terminal events.
5. **New, and it limits chat: a chat message cannot push a notification without changing a rule.** `AGENTS.md:85-86` says a push exists only because an order changed state, and the orders trigger in `0047` is the only writer of a notification row. A chat push is a deliberate change to that rule, and you decided against it for now (section 3).

---

## 3. What you have decided

Your answers came on 20 December 2026, through main. Each one is a decision now, not an assumption, and the reason is recorded once here rather than repeated in every phase.

1. **Chat applies to every vendor.** Why: the scrub and the close rule have nothing to do with the shop type, and a second rule for one type is the rule that gets forgotten.
2. **No push for a chat message at first.** Why: `AGENTS.md:85-86` makes a push legal only when an order changed state, and a message is not one. The vendor board shows a count because it is live.
3. **48 hours after the order finishes, then gone for good, and a dispute is settled from the order record and not from the chat.** Why: a promise that a shop's conversation does not live here forever.
4. **The Mart opens with packaged goods only, and says so on its own page.** Why: the app drops every weight item (`packages/catalog/lib/src/data/catalog_mapper.dart:83-93`) and the server refuses one (`supabase/migrations/0166_place_order_options.sql:146`), so a produce aisle would be a lie on day one.
5. **A missing item: the line is cancelled and the bill recalculated before the rider leaves, with no substitution.** Why: your Q22 already said so (`docs/rules-v1.md:61`), there is no wallet to make a difference good, and substituting without asking is the worst-rated model in the Cairo study.
6. **A cancelled line pushes to the customer.** Why: it changes what they pay in cash, and otherwise they find out at the door. This is the one exception to the push rule, granted because it is money.
7. **Stock at zero: the item sells itself out.** Why: two switches that can disagree is the worse answer, and the sold-out switch is already instant.
8. **The Mart is an ordinary vendor that only an admin controls.** One vendor row, one branch row, the ordinary item table, the ordinary order path, nothing forked. What makes it different is who holds the keys: an admin creates it, an admin owns its items and prices, and no vendor login manages it. Why: you said so on 20 December, and because every menu function already accepts `is_admin()` (`supabase/migrations/0052_vendor_menu.sql:39` and `:78`, `0118_vendor_item_needs_preparation.sql:47`, `0152_vendor_menu_pending_category.sql:39`, `0171_vendor_item_options_submit.sql:35`), so the ordinary path already lets an admin do the work without a second login.
9. **Mart commission zero, and the Mart kept out of the settlements list.** Why: you are both sides of that order, and the Mart must never appear as a vendor owed money. That is one filter line in `admin_settlement_accounts` (`supabase/migrations/0059_admin_riders_and_settlements.sql:149-165`), not a fork of the money path.
10. **Mart price and menu edits go live, not through the approval queue.** Why: the queue exists to stop a vendor changing a price behind your back, and that cannot happen to you.
11. **The Mart is orderable while it is hidden.** A customer with the link can open it and order. Why: you said so on 20 December, and it decides what phase 1 may close; the shop page, its items and its name stay readable by id, and only the list, the tiles and search skip it.
12. **Everything is proven on the test project, and production is migrated once at the end.** Why: your rule, and the repo already enforces it; the cost is one long window rather than five short ones, and section 6 says what that costs.
13. **Chat takes the easy path, and every case is still answered.** Why: the simplest thing that works is a table, one send function, one read policy and a sweeper; where the easy path accepts a limit instead of solving it, phase 2 says so in one line.

**Still open, and it only matters when the home kitchen phase starts:** capacity, per slot or per day (section 5).

---

## 4. The phases you can build now

### Phase 1. Hiding your own address

**The check you asked for: your reasoning is right, and it is worse than the one line I gave you.**

- `branches_read` is `for select using (true)` (`supabase/migrations/0017_rls.sql:87`), so every branch row is readable by anyone holding the app's own public key, guests included. That row carries `address`, `phones` and `location` (`supabase/migrations/0003_vendors.sql:48-50`). Hiding a shop from the list does not hide its row, so the Mart's storage address and its phone are readable the moment the row exists.
- It does not stop at the branch. `vendors_read` is `status = 'active' or is_admin() or is_vendor_member(id)` (`supabase/migrations/0017_rls.sql:86`), and a hidden Mart still has to be active to sell anything (`supabase/migrations/0165_place_order_lines_with_options.sql:51`), so its vendor row is readable too.
- And the catalogue follows the vendor: every read of items, categories, option groups, variants and their prices goes through `catalog_vendor_visible` (`supabase/migrations/0022_catalog_visibility.sql:12-19`, policies at `:55-73`), which answers true for any active vendor. So a hidden shop would be unlisted and completely readable.

**And your answer that the Mart is orderable changes the fix.** A customer with the link has to be able to open the shop and build a cart, so the shop page, its items and its name must stay readable. That means the rule cannot close the catalogue, and it must not close the vendor row either: the customer's order read embeds the shop's name through that row (`packages/orders/lib/src/data/supabase_orders_gateway.dart:166-176`, read into the part at `packages/orders/lib/src/data/orders_mapper.dart:26`), so hiding the row would blank the shop's name on tracking and in past orders. The QA pass found exactly that, and it is right.

So the rule protects the one thing that is nobody's business, which is where the stock is, and leaves everything a customer needs to order.

**What ships.** One migration and one test file.

- `vendors.is_hidden boolean not null default false`, with a comment naming it the Mart's, written by an admin only. No vendor can hide itself, so the flag never becomes a vendor feature by accident.
- `branches_read` replaced: a branch row of a hidden vendor is readable only by that vendor's staff and by an admin. This is the line that protects the address, the phones and the pin.
- `catalog_vendor_cards` splits by how it is called. With a vendor id it still answers for a hidden vendor, so a link opens the shop and a cart can be built. With no id, which is the list, it skips hidden. Its `branch_address`, `branch_phones`, `lat`, `lon` and `distance_m` come back null for a hidden vendor (`supabase/migrations/0228_vendor_map_points.sql:43-44`, `:48-50`, values at `:128-140`, the list filter at `:152`).
- `search_dishes` skips a hidden vendor (`supabase/migrations/0159_test_vendors.sql:188`).
- The home tiles need nothing: they are a client-side filter over the same list (`packages/catalog/lib/src/domain/home_category.dart:37-40`, `packages/catalog/lib/src/domain/home_data.dart:57`), so the list filter covers them.
- Left readable on purpose, and this is a choice you should see: the vendor row and the catalogue, because the Mart has to be orderable. `branch_hours` and `branch_closures` stay readable too (`supabase/migrations/0017_rls.sql:88-89`); they carry times, not a place.
- Tests, as `anon` and as a signed-in customer: a hidden shop's branch row returns zero; the card by id returns the shop with a null address, phones and point; the list and the search return nothing; an order placed from the Mart shows the shop's name on tracking and in past orders; as its staff and as an admin everything returns.

**What "hidden" means now, said plainly.** Unlisted, and its address is private. Anyone holding the id can read its name, its items and its prices, because that is what being orderable requires. If you would rather nobody but you could order from it, that is a different decision and it takes the cart away from the link.

**Depends on:** nothing.

**What each side sees afterwards.**
- Customer: the Mart is absent from the list, the tiles and search; a link to it opens the shop, and a cart can be built; no address, no phones, no pin.
- Vendor: nothing. A vendor cannot hide itself, and the flag is an admin write.
- Rider: unchanged. He gets the door from the function, not from the table.
- Admin: reads everything and sets the flag.

**What is still missing at the end of it.** Nothing for the Mart. When a home kitchen arrives, this rule is half of what hides her: it hides the address, and the held phase adds the other half, hiding her by type so nobody has to remember a tick.

---

### Phase 2. Chat, one thread per vendor part

**What ships.** One migration, one test file, one panel in the customer app, one panel in the vendor dashboard.

The thread belongs to a vendor part, not to the order, because a part is what one shop sees and what one status closes (`order_parts`, `supabase/migrations/0006_orders.sql:37-62`).

- **The table.** `part_messages`: id, part_id (references `order_parts`, on delete cascade), sender_id (references `users`), sender_role, body (text, 1 to 500 characters, the same kind of technical guard the order note uses at `supabase/migrations/0166_place_order_options.sql:130`), created_at. No attachments, no edits, no soft delete: the only delete is the 48-hour one.
- **The send function.** `send_part_message(p_part_id, p_body)`, security definer, one way in.
  - The caller must be the order's customer, or staff of the part's vendor. An admin reads and does not post, which is what the screens say. That is the same test the read policies already use, minus the admin (`supabase/migrations/0025_part_hold_flag.sql:44-52`, `is_vendor_member` at `supabase/migrations/0023_indexes_and_policy_perf.sql:41-45`). Anyone else gets `part_chat:not_allowed`.
  - A held order's part is invisible to the shop (`supabase/migrations/0025_part_hold_flag.sql:43-44`), so a message written there would be read by nobody. A send on a held part is refused with `part_chat:held`, and the customer sees the reason rather than a message that went nowhere.
  - The part must not be at a terminal step. The step list already says which steps end a part: `status_steps.is_terminal` (`supabase/migrations/0005_status.sql:13`), true today for delivered, cancelled, rejected and collected (`:29-55`). A message after that gets `part_chat:closed`.
  - The order must not have finished more than 48 hours ago, otherwise `part_chat:expired`. That is a second lock on the same door as the sweeper, so a message cannot slip in between two sweeps.
  - The body is scrubbed before it is stored (below). The original is not kept, so there is nothing to redact later.
- **The scrub.** One helper, called by the send function, on every vendor, no type check. This is the part that makes the promise real, so it is written as rules, not as a filter:
  - The branch's `address` (`supabase/migrations/0003_vendors.sql:48`) and every value in `address_i18n` (`supabase/migrations/0051_vendor_branch_update.sql:42`) are matched after the repo's own normalisation (`menu_search_key`, `supabase/migrations/0052_vendor_menu.sql:16`), so a doubled space or an Arabic alef variant does not walk past. A match is replaced with a fixed marker.
  - Any run that looks like a phone: seven or more digits once spaces, dashes, brackets and a leading plus are gone, which is the test the delivery phone already gets (`supabase/migrations/0156_address_details.sql:139-143`). Arabic-Indic digits are folded to Latin first, because a number typed on an Arabic keyboard is still a number.
  - `wa.me`, `tel:` and any link that carries a number, same rule. The rider's own WhatsApp helper shows the shapes a number arrives in (`packages/rider/lib/src/domain/rider_whatsapp.dart:1-20`).
  - The replacement is a fixed marker with its own line in both languages, not an empty space, so the reader knows something was taken out rather than thinking the sentence broke.
- **The read policy.** `part_messages_read`, the same three callers as `order_parts_read` (`supabase/migrations/0025_part_hold_flag.sql:44-52`), and no rider. He is not in this conversation; his card already carries both numbers (`supabase/migrations/0084_rider_order_functions.sql:42-46`).
- **Live updates.** `part_messages` joins the `supabase_realtime` publication with the guarded block `supabase/migrations/0050_vendor_live_orders.sql:31-39` uses, and the customer app subscribes on the channel it already holds for the order (`packages/orders/lib/src/data/supabase_order_live_updates.dart:26-49`) only while a thread is open. `AGENTS.md:110` keeps realtime to the active-order screen, which this is.
- **The 48 hours.** A setting `part_chat_retention_hours`, default 48, because a business value is a setting and not a constant (`AGENTS.md:50-53`, the setting helpers at `supabase/migrations/0010_settings.sql:83-90`). `sweep_part_messages()` deletes every message of an order that finished more than that many hours ago, scheduled every 15 minutes with the guarded pg_cron block from `supabase/migrations/0062_vendor_alert_cron.sql:5-13` (pg_cron is already in use for the vendor alert sweep, so nothing new is added to the stack).
- **"The order finished", defined.** Every part of the order is at a terminal step (`status_steps.is_terminal`), and the finish time is the latest terminal `order_events.at` for that order (`order_events` is append-only, `supabase/migrations/0005_status.sql:66-70`). It is not `orders.derived_status`, for the reason in section 2 item 4. A finished part whose order still has a live part keeps its messages readable until the order itself finishes, which is what "48 hours after the order finishes" says.
- **The two screens.** A "message the shop" row on each part card on the tracking screen (`packages/orders/lib/src/presentation/widgets/tracking_part_card.dart` is one card per part), and a message count plus a panel on the vendor board card (`web/src/app/page.tsx`, the board in `web/src/features/orders`). Both read the same table.

**Depends on:** nothing.

**What each side sees afterwards.**
- Customer: one thread per shop in the order, opened from that shop's card. Read-only with a line saying why once the part is delivered, cancelled or rejected, and gone 48 hours after the whole order ends.
- Vendor: a count on the order card and a panel to answer in. The compose box says plainly that an address or a phone number will not go through, so nobody writes a message twice and wonders.
- Rider: nothing at all. He has no thread.
- Admin: reads any thread from the order screen, and cannot post.

**What is still missing at the end of it.** No push on a message (decided: no, for now), no pictures or voice notes, no unread count outside an open screen, and nothing in the thread survives the 48 hours, which is the point.

**The cases, answered one by one, and where the easy path accepts a limit.** Every one of these is in the phase, not left for the build to discover.

- **A message at 47:59:59, or while the sweeper is running.** The send function checks the finished time inside the same transaction as the insert, and the sweeper deletes by the same computed time, so a message either lands before the window and is deleted with its siblings, or is refused. No message can survive the sweep that should have taken it.
- **A part that never reaches a terminal step.** A part can sit open for ever: nothing auto-cancels a part, and the vendor alert repeats indefinitely (`supabase/migrations/0062_vendor_alert_cron.sql`). So the sweeper also deletes by age, at `order_parts.created_at` plus `part_chat_max_age_days` (default 7), whatever the status. The 48 hours after the order finishes stays the rule; the maximum age is the backstop for an order that never finishes.
- **A shop that never opens the thread.** No push, so the shop may not know. The customer's screen says the message is not read yet, and Help still reaches you on WhatsApp, which is the route `docs/rules-v1.md` 6.2 already defines for a stuck order. **The limit being accepted:** a shop that never opens the dashboard cannot be reached by chat, and the only escalation is Help.
- **The scrub cannot keep the whole promise.** A string matcher catches the address typed out and any number in digits. It does not catch "the building with the blue door behind the mosque", or a number split across two messages. **The limit being accepted:** the promise is "her address and her number never appear in the app", not "she can never tell you where she lives". The compose box says what is removed, and nothing claims more.
- **The copy that outlives the retention.** The nightly dump to R2 keeps a copy of every table (`docs/production-go-live.md`, "The nightly backup", `.github/workflows/db-backup.yml`), so "gone" means gone from the app and from the database, not from a dump taken while the message existed. **The limit being accepted, and it is yours to close if you want:** a dump retention window is a separate decision, and the plan does not change the backup.
- **A cancelled line, and whether the thread closes on it.** It does not: cancelling a line leaves the part's own status where it was, so the thread stays open and the customer can still ask why the bill changed. Only a part that ends closes its thread.
- **A cancelled or rejected part.** The thread closes, as you asked, and the reason is on the order (`part_outcomes`, read at `packages/orders/lib/src/data/supabase_orders_gateway.dart:174-176`), so the customer is not left with a silent thread and no explanation.
- **Fifty messages, or two staff on one thread.** The table takes any number; the screen shows the last page. Two staff posting at once is two rows, and the thread is ordered by `created_at`. No lock is needed and none is added.

---

### Phase 3. The Mart

**What ships.** One migration, one admin route, one notice on the shop's page, and one app change (the notice).

The Mart is an ordinary vendor. Nothing is forked: it is a `vendors` row with type `market` (`supabase/migrations/0003_vendors.sql:15-19`), one branch row, items in the ordinary `items` table, and orders through the ordinary `place_order`. What makes it the Mart is that an admin owns it and no vendor login does.

- `items.cost_price bigint`, in piasters, nullable, so what you paid per item has a home. Money is integer piasters only (`AGENTS.md:108`).
- **The cost is not public.** `0033` grants `select` on every table to `anon` and `authenticated` (`supabase/migrations/0033_api_role_grants.sql:26-30`), and row level security only decides rows, so a new column is readable by anyone holding the app's key: `GET /items?select=cost_price` answers for any active shop. So the migration revokes the column from both roles (`revoke select (cost_price) on items from anon, authenticated`) and the admin reads it through a security-definer function. The app never asks for it: its item read names its columns (`packages/catalog/lib/src/data/supabase_catalog_gateway.dart:20-26`). The same fix is owed to `stock_qty` in phase 4, and it is written there.
- **A margin read for the card:** per item, price minus cost, and the period's sales from `order_items`. Two things it must do or the number lies: leave out lines whose `cancelled_at` is set and orders that were cancelled (`supabase/migrations/0006_orders.sql:82`, and `orders.cancelled_at` at `:23`), and subtract the discounts rather than counting gross. The card says plainly that it is price against the cost you typed in, not the cost of the exact units sold; the exact figure needs the purchase record from phase 4.
- **The money settings:** `commission_pct_override = 0` (`supabase/migrations/0003_vendors.sql:36`, written by `admin_update_vendor` at `supabase/migrations/0055_admin_vendor_management.sql:33`), and one filter in `admin_settlement_accounts` so the Mart never appears as a vendor owed money (`supabase/migrations/0059_admin_riders_and_settlements.sql:149-165`).
- **One admin route for its menu.** The admin console has no screen that creates an item (`web/src/app/admin` has no menu route; an item is created when an admin approves a vendor's queued edit, `supabase/migrations/0032_approve_item_edit.sql:77`). Every menu function already accepts `is_admin()` (`0052_vendor_menu.sql:39` and `:78`, `0118:47`, `0152:39`, `0171:35`), so the easy path is a route in the admin console that renders the existing menu board for a vendor the admin owns, with the admin session, plus one admin write that creates an item directly. No second item table, no second order path, no vendor login.
- **The page says what the shop is.** `vendors.notice_i18n jsonb` (the vendor row already has `description` at `supabase/migrations/0003_vendors.sql:27`, but nothing draws it: the app renders item descriptions only, `packages/catalog/lib/src/presentation/widgets/item_expanded_block.dart:90-93`). The notice is returned by `catalog_vendor_cards`, drawn under the shop's info card (`packages/catalog/lib/src/presentation/widgets/vendor_info_card.dart:85-112`) and as one line on the card, in both languages, written by an admin. The Mart's notice reads "packaged goods only, no fresh produce yet". That is a real app change (two surfaces, both languages, a golden test), not a server-only one.

**Hidden is not the same as unpublished, and phase 1 is what makes hidden mean hidden: unlisted, address private, still orderable from its link.** `vendors.status = 'draft'` (`supabase/migrations/0003_vendors.sql:29`) also stops a shop selling, because a vendor counts as sellable only when `status = 'active'` (`supabase/migrations/0165_place_order_lines_with_options.sql:51`) and `place_order` refuses otherwise (`supabase/migrations/0166_place_order_options.sql:149`). Draft is hidden and dead. The flag is separate, so the Mart is hidden and alive.

**Depends on:** phase 1, because a Mart with a public branch row is not hidden.

**What each side sees afterwards.**
- Customer: nothing at all until you clear the flag. Then a market with your items, in the list, the map and search, and one line on its page saying it is packaged goods only.
- Vendor: nothing. No vendor login manages the Mart, and no other vendor sees a difference.
- Rider: an ordinary shop with a pickup point (`supabase/migrations/0084_rider_order_functions.sql:42-44`).
- Admin: a row on `/admin/vendors` (`web/src/app/admin/vendors/page.tsx`, `admin_vendors_list` at `supabase/migrations/0055_admin_vendor_management.sql:121-141`) with the hidden flag beside its status, a menu route for the Mart, and the margin card.

**What is still missing at the end of it.** The Mart cannot count stock and cannot handle a missing item, so it is a shelf you can photograph and price, not yet a shop you can open. Weight is out on purpose (section 7).

---

### Phase 4. Stock on the Mart's items, and the record of what you bought

**What ships.** One migration, one field and one button on the vendor dashboard, no app change beyond "sold out".

- `items.stock_qty int`, null by default. Null means "not counted", so every item in the system today keeps behaving exactly as it does now, and only the items you count are counted. `items` has no quantity of any kind today (`supabase/migrations/0004_catalog.sql:15-32`), and the only thing called stock is the sold-out switch, which the repo says in words is not stock (`supabase/migrations/0118_vendor_item_needs_preparation.sql:13-16`).
- `item_stock_movements`: item, change, unit cost (may be empty), note, who, when, append-only like the ledger (`supabase/migrations/0008_ledger.sql:22-24` blocks update and delete the same way). The count is the sum of the movements and `items.stock_qty` is kept in step in the same transaction.
- Why movements and not a bare number: you asked for what you bought and what you sold to be recorded. Sales are already recorded in `order_items`; purchases are recorded nowhere. A movement is the purchase, with its cost, and the count falls out of it.
- The check goes into `place_order_lines`, the one resolver the cart's quote and the order both read (`supabase/migrations/0165_place_order_lines_with_options.sql:35-60`), and the refusal into `place_order` as `place_order:out_of_stock`. If the check lived anywhere else the cart could show one thing and the order charge another, which the repo already treats as a defect (`supabase/migrations/0079_quote_cart.sql:1-10`).
- The count comes down inside `place_order` with a row lock on the item, so two customers cannot take the last bag, and goes back up on the three paths that undo an order: a customer cancel (`supabase/migrations/0120_cancel_window_survives_auto_accept.sql:106-107`), a refusal (`supabase/migrations/0065_admin_record_refusal.sql:80-81`), and a vendor reject, which writes the event but stamps no lines (`supabase/migrations/0058_vendor_actions_and_history.sql:197`), so that restore has to read the part's status and not `cancelled_at`. Each path gets its own test.
- At zero the item goes sold out through the same writer the switch uses (`set_item_availability`, `supabase/migrations/0052_vendor_menu.sql:66`), so there is one switch and not two (decided, section 3 item 7). A purchase that brings the count back above zero turns it on again, and only a zero-count sold-out: a dish a vendor took off the menu on purpose stays off, which means the writer records why it is off rather than reading one boolean back.
- **One writer for the count.** `stock_qty` and the movement row are written together, in one function, and nothing updates `stock_qty` directly, because a dashboard field that writes the column while a sale writes a movement is two numbers that drift. A test asserts the column equals the sum of the movements after every path.
- **Two restores on one line.** A customer cancel and a vendor reject can land on the same part at once, and two restores is phantom stock that phase 5 then turns into a wrong bill. The restore is keyed on the line and happens once: a `restored_at` on the line, checked inside the same statement.
- **The two restore paths the code is missing today.** `admin_cancel_order` cancels every open part and stamps the lines and restores nothing (`supabase/migrations/0199_admin_cancel_reaches_the_audit_trail.sql:44-45`), and a pickup nobody collects has no step at all (`docs/rules-v1.md`, section 9: the no-show is not built, so `pickup_hold_min` has no reader). Both leave stock down for ever, so both get a restore, and the pickup one either reads the hold setting or the pickup no-show step is built with it.
- **The count is not public either.** Same grant as `cost_price` in phase 3: `revoke select (stock_qty) on items from anon, authenticated`, because `0033` hands every column to both roles (`supabase/migrations/0033_api_role_grants.sql:26-30`). The customer needs "can I buy it", not the number, and gets that from the item's availability.
- **A new refusal code needs copy in three places** or the customer reads raw text: the fixed map in `packages/cart/lib/src/presentation/checkout_failure_text.dart:20-58`, both ARB files, and a `quote_cart` code, because the check rides `place_order_lines` which the cart also calls (`supabase/migrations/0079_quote_cart.sql:1-10`).
- **One line out of stock refuses the order, not the line.** That is what an unavailable item already does (`quote_cart:item_unavailable`, `supabase/migrations/0167_quote_cart_lines.sql:80-81`), and the cart refuses before the confirm tap because the quote runs first. It is the easy path and it is consistent; the alternative is phase 5's line cancel, which is for an item that ran out after the order existed, not before.
- **Migration day.** An order placed before this phase was never counted down, so a cancel after the switch would restore stock that was never taken. Every counted item starts with a baseline movement, and the restore is skipped for a line whose part was placed before the baseline.
- **The row lock is a guarantee the suite cannot prove today.** Two customers and one bag is one `for update` inside `place_order`, but the 164 test files have no two-session harness (no `dblink`, no `pg_sleep`), so the plan says the lock is in the code and unproven by a test rather than pretending otherwise.

**One limit, said now rather than found later.** The count is on the item, and an order line points at a variant (`supabase/migrations/0004_catalog.sql:36-45`). An item sold in two sizes would share one count, so in v1 the Mart should not use variants on a counted item. Per-variant counts are a later change, not a hidden one.

**Depends on:** phase 3 (there has to be a shop to count for).

**What each side sees afterwards.**
- Customer: an item stops being buyable at zero, and a checkout that cannot be filled is refused at checkout instead of after the rider leaves. The phone needs to know whether it can be bought, not the number.
- Vendor: a count field beside the sold-out switch, and a way to add a purchase with its unit cost.
- Rider: nothing. An order that exists has already had its stock taken.
- Admin: a purchase record per item, a count that matches it, and the margin card from phase 3 now has real costs behind it.

**What is still missing at the end of it.** No low-stock warning, no automatic reorder, no count on a variant.

---

### Phase 5. A missing item

**What ships.** One migration, one control on the vendor board, one sweep, one line of copy.

The flow is already yours and it is written down: the shop marks the item out, the customer is told, the item is cancelled after 3 minutes, the rest of the order continues, and the customer makes no decision (`docs/rules-v1.md:61` and `docs/rules-v1.md:173`). The 3 minutes is a setting that already exists and has no reader (`unavailable_item_cancel_min`, `supabase/migrations/0010_settings.sql:65`). Today the vendor's only routes are to reject the whole part or to ask you to cancel the order (`docs/open-items.md:58-61`).

- `vendor_mark_line_unavailable(p_order_item_id)`, for the vendor's staff or an admin, only while the part has not been picked up. It writes the two columns that already exist and nothing writes (`order_items.is_unavailable` and `unavailable_at`, `supabase/migrations/0006_orders.sql:80-81`).
- A sweep, on the same guarded pg_cron block (`supabase/migrations/0062_vendor_alert_cron.sql:5-13`), cancels a marked line once the setting's minutes have passed: `cancelled_at`, then the part's `items_total`, the order's `items_total` and `total_payable` recomputed from the surviving lines. The rider's card already sums only lines with no `cancelled_at` (`supabase/migrations/0084_rider_order_functions.sql:63`), so the cash he collects is right by construction once the totals move before he collects.
- No substitution, and none of the wallet machinery a substitute would need, because there is no wallet: cash on delivery is a rule (`AGENTS.md:57`). Substituting without asking is also the worst-rated model in the Cairo study (https://theconsultantsmea.com/insights/online-grocery-delivery-greater-cairo-2026: "MAF Carrefour substituted items without asking for approval, and the replacements frequently differed from what the customer would have chosen").
- The customer is told, and the push for it is decided (section 3, item 6). That push needs two things the repo does not have yet: a writer, because only a change to `orders.derived_status` writes a notification today (`supabase/migrations/0047_push_notifications.sql:47-70`), and an amendment to `AGENTS.md:85-86`, which says a push exists only because an order changed state. The table already carries `part_id`, `type` and `params` (`supabase/migrations/0011_notifications_audit.sql:2-16`), so the shape is there; the rule is what changes.
- **The guard is on the cancel, not only on the mark.** Mark at 11:58, rider picks up at 11:59, sweep at 12:01: the bill moves after the cash was collected, and the ledger written at delivery keeps the old amount (`supabase/migrations/0105_rider_split_from_settings.sql:43-50`). So the sweep re-checks the part at cancel time and refuses to change a part that has been picked up, leaving the line to the refusal path that already knows how to charge for it.
- **The discount is recomputed with the bill.** `order_parts.vendor_discount`, `promo_discount` and `orders.discount_total` are set at placement, so recomputing only `items_total` and `total_payable` can leave a discount bigger than the food and a rider's cash below zero, which `docs/rules-v1.md` Q55 forbids. The sweep recomputes the promo split the same way the weight path does and clamps at zero.
- **The last line out.** If the cancelled line is the part's only line, the part is cancelled too, with its own status event, and the customer is told; if it is the order's only part, the order ends with it. Otherwise the rider is sent to a shop with nothing to carry.
- **A pickup order has no "picked up".** Its steps run ready then collected, so the guard above says nothing for pickup and the customer may already be at the shop. Pickup gets its own guard, at `ready_for_pickup`, with its own copy.
- **A mis-tap is undoable inside the window.** `unavailable_at` is written once and the sweep acts at 3 minutes, so a clear action inside the window takes the mark off and nothing else moves.
- **The vendor's card cannot carry the control yet.** `vendor_board_card` returns lines as a name and a quantity, with no line id, and hides cancelled lines (`supabase/migrations/0058_vendor_actions_and_history.sql:49-56`). It gains the `order_item` id, the unavailable and cancelled state, and the pickup state, or the button has nothing to point at.
- **A finished order must not start reading as "placed".** `derive_order_status` answers `'placed'` when every part is terminal but not all delivered and not all cancelled (`supabase/migrations/0016_status_and_refusal_triggers.sql:19-35`), and this phase makes that case common. The same migration fixes it: a mixed finished order answers `'delivered'` when any part was delivered, and `'cancelled'` when none was.

**Depends on:** phase 4 in practice, because a shop that cannot count runs out without knowing.

**What each side sees afterwards.**
- Customer: the line is marked out, then it is gone and the total is lower before the rider arrives.
- Vendor: a "ran out" control on each line of an order, and the bill fixes itself.
- Rider: a smaller amount to collect, on the card he already reads.
- Admin: the same change on the order screen, with the reason.

**What is still missing at the end of it.** No substitution, no partial refund of any kind (there is nothing to refund, the cash was never taken), and no note to the customer per item.

---

## 5. Home kitchens, held

**Status: written, not started, waiting on your own reading of Tablya and apps like it (20 December 2026).** Nothing above depends on it. When you come back to it, this is the order, and none of it has to be worked out again.

#### The store type, and what makes it a type rather than a flag

- One row in `vendor_types`, code `home_kitchen`, name الأكل البيتي in Arabic and Home Food in English, `is_active` true, and a sort order after the four that exist (`supabase/migrations/0003_vendors.sql:2-10`, rows at `:15-19`). `vendors.type_code` already points at that table (`:23`). No table or column changes.
- **What the type decides, so it is a type and not a label.** Five rules hang off it and none of them is a checkbox an admin can forget: her branch row is hidden from customers without anybody setting `is_hidden` (the phase 1 rule, keyed on the type as well as the flag); she takes scheduled orders only, with 30 minutes as the floor, and no "now" order at all; a cart cannot hold two of her; she is delivery only, and a pickup order from her is refused; and she cannot go live without the trust mark. A flag could be forgotten on one row and the address would be public, which is why it is a type.
- **What the customer sees for the type:** her chosen name, her photo, her items, her hours, the badge when she has one, and a time to pick instead of a "now". No address, no phone, no pin, and no pickup option. She appears in the list and in search like any shop; there is no separate tile (section 3, item 13).
- **The phase 1 rule, keyed on the type as well as the flag.** Her branch row is hidden from customers whether or not anyone ticked `is_hidden`, and the card's address, phones, pin and distance come back null for her. One helper answers both questions. Her shop, her items and her name stay readable by id, exactly as the Mart's do, because a customer has to be able to open her page and order.
- A SQL test that a signed-in customer reads zero branch rows for a home kitchen and one for a restaurant, that the card by id answers for her with nulls, and that her own staff and an admin read her branch.
- The rider still gets the door, from the function (`supabase/migrations/0084_rider_order_functions.sql:33`, `:42-43`). He is the one stranger with her address, and her onboarding says so.
- Two surfaces to test, because they draw nothing only when the field is empty: the shop page (`packages/catalog/lib/src/presentation/widgets/vendor_info_card.dart:102-112`) and the cart's Call and WhatsApp row (`packages/cart/lib/src/presentation/widgets/checkout_help_row.dart:55-67`).

#### Scheduled ordering, 30 minutes minimum

This is here rather than with the four because it is why you asked for it: "the moms can't cook many orders in one hour in rush our for foreigner students in ramadan so schedule order on moms okay but not less than 30 min at least". A mom cannot cook through a rush, so a home kitchen is not usable without it.

What already exists, so this is a build and not a design: `orders.scheduled_for` (`supabase/migrations/0006_orders.sql:11`, indexed at `supabase/migrations/0012_indexes.sql:7`), `order_parts.release_at` (`supabase/migrations/0006_orders.sql:54`), and `place_order` writing `now()` with a comment that says exactly what is missing (`supabase/migrations/0166_place_order_options.sql:284-286`). Four settings are seeded and read by nothing: `scheduled_min_lead_min` 60, `scheduled_dispatch_lead_min` 30, `scheduled_free_cancel_before_min` 60, `scheduled_vendor_release_min` 60 (`supabase/migrations/0010_settings.sql:71-74`). `vendors.supports_scheduled` exists and nothing reads it (`supabase/migrations/0003_vendors.sql:34`). The rules are agreed (`docs/rules-v1.md:204-211`) and the shape is written (`docs/design/vendor-weight-and-scheduled-note.md`, section 2).

What ships:

- **The floor, in one place.** `scheduled_min_lead_min` changes from 60 to 30, because that is your number and a business value is a setting and not a constant (`AGENTS.md:50-53`). It is the same setting the app and the server both read.
- **One function answers the slots, and two callers read it.** `order_slots(p_vendor_id, p_date)` returns the slots a customer may pick for that shop that day: the shop's open hours for the day, minus anything closer than the floor, minus slots already full, in Cairo time. The cart renders exactly that list, and `place_order` re-checks the chosen `scheduled_for` against the same function and refuses with `place_order:slot_unavailable`. The app never computes a slot itself, which is the rule that keeps the cart's price and the order's charge the same (`supabase/migrations/0079_quote_cart.sql:1-10`): one function answers, the other checks, and there is no second opinion to disagree with.
- **The order carries the slot.** `place_order` writes `scheduled_for` and `release_at`, the alert and dispatch clocks count back from `release_at` using the settings that already exist, and a scheduled part does not sit in the live columns before its release (the board bucket in the design note, section 2).
- **The vendor board gets a Scheduled tab**, with the slot on the card and no accept countdown, because there is nothing to race.
- **The customer app gets a slot picker** and the order screen shows the slot instead of an estimate.
- **A home kitchen never takes a "now" order.** Its earliest slot is the floor, and the picker is the only way to order from her.
- **The three questions in the written design, settled or defaulted.** A slot when the shop is closed is not offered, because the list is built from the shop's hours, and `docs/rules-v1.md:207` already says the time cannot be chosen. `scheduled_vendor_release_min` stays 60, a setting. The shop cannot start early: the slot is the promise, and starting early is how a bag goes cold.

#### One mom per order, delivery only, and onboarding

- A new check in `place_order` and `quote_cart`: a cart may hold any mix, but not two home kitchens. The new refusal code sits beside the one that already counts vendors (`place_order:too_many_vendors`, `supabase/migrations/0166_place_order_options.sql:171-175`). The cart holds three vendors today (`supabase/migrations/0160_multi_vendor_cart_on.sql:1-15`) and the app already asks before a second one (`supabase/migrations/0158_one_vendor_per_cart.sql:1-20`), so the prompt exists and only the reason changes.
- Delivery only: a pickup order from a home kitchen is refused, because pickup would hand a customer the address her page exists not to show.
- The type appears in the admin console's create form, which today offers a fixed list of four (`web/src/features/admin-vendors/domain/vendors.ts:13` and `:25`). One line, and it is the line that decides whether a mom can be created at all.
- Onboarding, unchanged from the way any shop is created: an admin creates the vendor with the type and its one branch (`admin_create_vendor`, `supabase/migrations/0055_admin_vendor_management.sql:6-31`), then adds her phone as staff (`:104-119`). There is no vendor self sign-up: the rider side has one (`supabase/migrations/0204_role_codes.sql`, `0205_rider_self_signup_switch.sql`) and the vendor side does not.

#### The trust mark

- `vendors.trust_checked_at` and `trust_checked_by`, written by one admin function, and `is_verified` added to what `catalog_vendor_cards` returns (`supabase/migrations/0228_vendor_map_points.sql:24-50` is where the returned columns are declared), so the card and the page draw a badge without a second read.
- The toggle sits on `/admin/vendors` (`web/src/app/admin/vendors/page.tsx`), next to the hidden flag from phase 1.
- By hand at first: she sends a video, you watch it, you tick a list, you set the flag. Homakl puts it on its own front page: "Every kitchen is verified on video. Before a cook can sell, they record a walkthrough of their kitchen. Our team reviews it. Verified kitchens carry a badge you can see" (https://homakl.com/). No new screen is needed to start.
- This one was taken as recommended, not answered. You can strike it, and a mom would then go live on your judgement alone.

#### The one question left inside this phase: capacity

A slot that takes ten orders for one o'clock is the same rush you named, so a cap is needed. Is it drawn per slot, per day, or both?

Recommend: per slot, with the day count beside it as a second setting.
Why: a day cap alone still lets ten orders land at one o'clock, and a slot cap alone lets her take five an hour all afternoon, which is a supply problem she can see for herself. Two numbers, one check each, and both are settings (`AGENTS.md:50-53`).

One word when you get here: slot, day, or both.

---

## 6. How it ships: option 1, chosen

Everything is built and proven on `marketak-test`, and production is migrated once, in a single hand-run window, after phase 5 is proven.

- **Per phase:** the migration goes to `marketak-test` on merge and again nightly (`.github/workflows/ci.yml`, `db-nightly.yml`). The proof is the SQL suite, the dashboards on the test secrets (`web-deploy.yml:71-72`), and the Mart ordered on test by you.
- **The window, in order:** hand-run `.github/workflows/production-migrate.yml`; redeploy the dashboards to production (`web-deploy-production.yml:38`); upload one `.aab` with `app_env=prod` (`android-aab.yml:17-26`); then set the Mart up on production, because a migration carries no data and its items, cost prices and stock baseline have to be entered or seeded there; then clear the hidden flag.
- **What it costs:** one long sitting rather than five short ones, and five migrations landing together, so a problem found in production has five suspects. Production's migration ledger sits five files behind main until the window opens.
- **What it buys:** nothing touches production until all of it is proven, which is your rule, and the Mart never trades on production before it can count stock and handle a missing item.
- **How far behind production is today cannot be read from the repo.** Each project tracks its own applied files in `public._ci_migrations`, and `.github/workflows/db-state-check.yml` answers it in one run. It decides how big the window is, not whether it works.
- **The two options not taken, so they are not reopened:** one window per phase, which is five chances to start the wrong workflow and a phase that cannot be pulled back after promotion because a migration is never edited; and two batches, which leaves the Mart orderable on production with no stock count in between.

---

## 7. What is out of scope

- **Weight, for now.** The Mart opens packaged goods only and says so. The flow is agreed (`docs/rules-v1.md:222-228`) and written (`docs/design/vendor-weight-and-scheduled-note.md`, section 1), so it is a build whenever you want it, not a decision.
- **Substitution.** A missing item is cancelled, not replaced.
- **A wallet, a card, or a refund.** Cash on delivery only (`AGENTS.md:57`). A cancelled line lowers the bill before the rider collects; nothing is credited.
- **Low-stock warnings, automatic reordering, supplier invoices, expenses.** The purchase record is the whole of the cost side.
- **A count per variant.** Phase 4 says why, and says what to do instead.
- **Mom self sign-up.** Vendors are admin-created; that does not change in the held phase either.
- **Any change to the rider flow, the delivery fee, or how a part's status is set.** The fee stays one amount on the order, never split per shop (`docs/rules-v1.md:26`), and the steps stay a configuration table (`AGENTS.md:90`).
- **The licence question.** Egypt has no home-kitchen licence, and food inspection moved to NFSA on 1 January 2026 (https://en.amwalalghad.com/egypts-nfsa-now-oversees-local-food-market-starting-1-january/). What a mom signs, what you check before she goes live and what you say to a customer is a decision and a page, not code, and it belongs with the held phase.
- **Dark stores, a 15-minute promise, a subscription, own-brand lines, ad tech, a picker app.** Every one of those needs a city of millions, and the Cairo study says why they are not the thing to copy (https://theconsultantsmea.com/insights/online-grocery-delivery-greater-cairo-2026).
- **Chat attachments, voice notes, read receipts, editing a message, and a push on a message.** Text only, one way, then gone.

---

## 8. What I could not verify

- **Anything about the live database.** I read the repo at `0cb7de8` and nothing else. No migration, no project, no data was touched, and every "today" in this document means "at that commit".
- **How far behind production is.** What has been applied lives in `public._ci_migrations` inside each project, not in the repo, so I cannot tell you whether production is at 0235 or further back. `.github/workflows/db-state-check.yml` answers it in one run, and the answer changes how long the window is.
- **Whether the Mart needs a food-handling licence.** The sources show no home-kitchen category and a proposal asking for one to be invented (https://egyptforum.gov.eg/proposals/11927), which is evidence of absence, not a ruling, and the Mart's own case depends on what you sell.
- **Whether NFSA would treat a home kitchen as licensable at all.** A lawyer's answer, and it may differ by governorate. It matters for the held phase, not for the four.
- **Whether talabat has home cooks in Egypt.** I found its home-cook route only in Ras Al Khaimah, and its own listing says features vary by country.
- **Breadfast's current product count and store count.** The 6,000 to 7,000 figure per fulfilment centre is Sacra's, not the company's.
- **The two competitor claims I re-checked today, and the rest I did not.** I re-fetched https://homakl.com/ (the video verification and the badge are on its front page, quoted in the trust mark section) and https://theconsultantsmea.com/insights/online-grocery-delivery-greater-cairo-2026 (the out-of-stock numbers: 2% to 4% for the dark stores, 12% to 22% for the supermarket apps, 8% for talabat mart). The rest of the competitor picture in `docs/research-competitive-gaps.md` I read but did not re-fetch, and its URLs are still the ones to check.
- **Whether 48 hours is long enough for a real dispute.** I found nothing on how long a customer takes to complain about a grocery order in Egypt, and you decided it anyway: 48 hours, then gone.

---

## 9. What happens next

Your answers become rows in `docs/decisions-log.md` with the date and your words, the way every other decision in this repo is recorded. A rule that changes behaviour goes into `docs/rules-v1.md`, and anything left open goes into `docs/open-items.md`.

Each phase above is then its own migration and its own pull request, in this order, with its own tests. Phase 1 goes first because without it the Mart's own address is public the day its row exists. The home kitchen work waits at your instruction, and section 5 is the whole of it.
