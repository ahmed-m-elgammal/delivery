# Plan v2: the Mart, home kitchens and chat, in phases

Written 20 December 2026 against `main` at commit `0cb7de8` (229 files in `supabase/migrations`, highest number 0235; 164 files in `supabase/tests`). Nothing below is built. This is a plan and the commit that carries it changes no code.

Every "Marketak has" and "Marketak lacks" claim was read again in the repo at that commit, not carried over from the two earlier documents, and each one names the file and the line. Where an earlier document is now wrong or leaves something out, section 2 says so. Where I could not check something, section 6 says so instead of guessing.

---

## 1. The one screen: the phases, in order

| # | Phase | What ships | Needs |
| --- | --- | --- | --- |
| 1 | Privacy | The home-kitchen shop type and the rule that hides her address, her phones and her pin in the database, not on a screen | nothing |
| 2 | Chat | One thread per vendor part, in Postgres beside the order, scrubbed on the way in, closed when the part ends, deleted 48 hours after the order finishes | nothing |
| 3 | The Mart, hidden | Your own market shop, invisible to customers, packaged goods only and saying so, with what you paid recorded and the margin on a card | nothing |
| 4 | Stock | A count on an item and a record of what you bought; the count refuses the order and the item sells itself out at zero | 3 |
| 5 | A missing item | The shop marks a line out, the customer is told, the line leaves the bill 3 minutes later, no substitution | 4 |
| 6 | Scheduled ordering | The customer picks a time later today, never sooner than 30 minutes, and the shop takes only what it can cook in that hour | nothing |
| 7 | Home kitchens live | The type becomes a real shop: one mom per order, delivery only, admin onboarding, no address anywhere, and no "now" order at all | 1 and 6 |
| 8 | Trust mark | A video you watch and a badge the customer can see, before a mom goes live | 7 |
| 9 | Weight | A kilo of tomatoes, deferred by your answer: the Mart opens packaged goods only | 3 |

Phase 1 cannot wait and phase 7 cannot happen without phase 6, because a mom cannot cook through a rush. The rest are independent, so their order is a choice: the thing that cannot be undone, then the one surface where a mom could leak her own address by typing it, then your own shop and its two gaps, then scheduling, then the moms and their badge. Weight is last because you deferred it. If you would rather the Mart came before chat, nothing in chat blocks it.

---

## 2. What the two earlier documents get wrong or leave out

I re-read both at this commit. Most of what they say still holds, and I have not repeated it all here. These are the places where they are wrong, out of date, or silent about something that matters.

1. **v1 says the customer app needs nothing for privacy ("Customer app. Nothing to build", `docs/plan-mart-and-home-kitchen-v1.md`, section 2.1).** That is true, but it undercounts where the phones reach. Besides the vendor page, the branch's phones draw a Call and a WhatsApp button under the cart for any single-vendor cart (`packages/cart/lib/src/presentation/widgets/checkout_help_row.dart:55-67`, numbers carried from the card at `packages/catalog/lib/src/data/catalog_mapper.dart:63-66` and `packages/catalog/lib/src/domain/vendor.dart:106`). Both surfaces disappear only because an empty field draws nothing, so the test has to prove the two fields are empty, not that one page looks right.
2. **Both documents say a branch row holds her address, phones and map point (v1 section 2.1, research section 1). Still true**, and one thing they do not mention: `branch_hours` and `branch_closures` stay readable by anyone (`supabase/migrations/0017_rls.sql:88-89`). Those carry opening times, not a location, so the privacy rule does not need to touch them, and the test should say so on purpose rather than by omission.
3. **The research document says there is "no substitution idea anywhere in the schema" and that a line can only disappear when the whole order is cancelled (`docs/research-competitive-gaps.md`, gap 3).** Both still true, and the ground is better than it says: `order_items` already carries `is_unavailable` and `unavailable_at` (`supabase/migrations/0006_orders.sql:80-81`) and nothing writes either one (`supabase/migrations/0069_admin_kpi_operations.sql:36` says so in words). So the missing-item flow is two dead columns and one missing action, not a new table.
4. **The research document treats the weight flow as a design nobody has decided (`docs/research-competitive-gaps.md`, gap 4).** It is decided and written: `docs/rules-v1.md:222-228` is the agreed rule, and `docs/design/vendor-weight-and-scheduled-note.md` section 1 is the server shape and the screen. What is missing is the build; the two choices inside it are decided (section 3, items 12 and 13).
5. **Both documents treat "a home cook cannot cook on demand" as a new idea to design.** Scheduled orders are already in version one and agreed (`docs/rules-v1.md:204-211`), with the server shape written (`docs/design/vendor-weight-and-scheduled-note.md` section 2) and three questions open in that note, which phase 6 answers or defaults. What is missing is the build.
6. **v1 cites the weight refusal at `supabase/migrations/0119_auto_accept_parts_without_preparation.sql:144`.** That line exists, but the refusal a customer meets today is in the live `place_order` at `supabase/migrations/0166_place_order_options.sql:146`.
7. **New, and it changes the chat design: "the order finished" cannot be read from `orders.derived_status`.** `derive_order_status` answers `'delivered'` only when every part is delivered and `'cancelled'` only when every part was cancelled or rejected; an order with one delivered part and one rejected part falls through and returns `'placed'` (`supabase/migrations/0016_status_and_refusal_triggers.sql:19-35`). So the 48-hour clock has to be computed from the parts and their terminal events, not from the order row.
8. **New, and it limits chat: a chat message cannot push a notification without changing a rule.** `AGENTS.md:85-86` says a push exists only because an order changed state, and the orders trigger in `0047` is the only writer of a notification row. A chat push is a deliberate change to that rule, not a detail (decided: no chat push at first).
9. **My own first draft was wrong about cook on demand, and your answer today settles it.** I had written that a mom setting her hours for the day and publishing today's dish was enough for now, with the slot later (assumption 14 in the first draft of this document). You said no: a mom cannot cook many orders in one hour in the Ramadan rush, so the customer schedules and the earliest slot is 30 minutes out. Scheduled ordering is therefore phase 6, and a home kitchen does not take an "now" order at all.

---

## 3. What you have decided, and the one thing still open

Your answers came on 20 December 2026, through main. Each one is a decision now, not an assumption, and the reason is recorded once here rather than repeated in every phase.

1. **Chat applies to every vendor.** Why: the scrub and the close rule have nothing to do with the shop type, and a second rule for one type is the rule that gets forgotten.
2. **No push for a chat message at first.** Why: `AGENTS.md:85-86` makes a push legal only when an order changed state, and a message is not one. The vendor board shows a count because it is live.
3. **48 hours after the order finishes, then gone for good, and a dispute is settled from the order record and not from the chat.** Why: a promise to a mom that her conversation does not live here forever.
4. **The Mart opens with packaged goods only, and says so on its own page.** Why: the app drops every weight item (`packages/catalog/lib/src/data/catalog_mapper.dart:83-93`) and the server refuses one (`supabase/migrations/0166_place_order_options.sql:146`), so a produce aisle would be a lie on day one.
5. **A missing item: the line is cancelled and the bill recalculated before the rider leaves, with no substitution.** Why: your Q22 already said so (`docs/rules-v1.md:61`), there is no wallet to make a difference good, and substituting without asking is the worst-rated model in the Cairo study.
6. **A cancelled line pushes to the customer.** Why: it changes what they pay in cash, and otherwise they find out at the door. This is the one exception to the push rule, granted because it is money.
7. **Stock at zero: the item sells itself out.** Why: two switches that can disagree is the worse answer, and the sold-out switch is already instant.
8. **The Mart runs from the vendor dashboard with your own login as its staff.** Why: the admin console has no screen that creates an item (`supabase/migrations/0032_approve_item_edit.sql:77`, `supabase/migrations/0052_vendor_menu.sql:205`), and the dashboard already lists every store a login serves.
9. **Mart commission zero, and the Mart kept out of settlements.** Why: you are both sides of that order, and the Mart must never appear in a list of vendors owed money (`supabase/migrations/0059_admin_riders_and_settlements.sql:149`).
10. **Mart price and menu edits go live, not through the approval queue.** Why: the queue exists to stop a vendor changing a price behind your back, and that cannot happen to you.
11. **Home kitchens are delivery only.** Why: pickup would hand a customer an address her page exists not to show.
12. **Weight is confirmed after accepting, no band is shown, and the customer gets a push with the final price.** Why: the written design assumes the first, and a band is a rule to police at the door with no card to reverse a charge.
13. **No browse tile for Home Kitchen.** Why: the tiles are a fixed list (`packages/catalog/lib/src/domain/home_category.dart:8-13`) and a new one is a design decision. She is in the list and in search anyway.
14. **A mom takes scheduled orders only, with 30 minutes as the floor.** Your words: "the moms can't cook many orders in one hour in rush our for foreigner students in ramadan so schedule order on moms okay but not less than 30 min at least". Phase 6 is that build, and phase 7 depends on it.

**Taken as recommended, and you can strike it:** the trust mark. A video you watch and a badge the customer sees, done by hand, before a mom goes live (phase 8). Why: Homakl does exactly this and says so on its own front page, it is the cheapest item in this plan, and one bad meal in one town travels.

**The one thing still open: capacity.** A slot that takes ten orders for one o'clock is the same rush you named, so a cap is needed. Is it drawn per slot, per day, or both?

Recommend: per slot, with the day count beside it as a second setting.
Why: a day cap alone still lets ten orders land at one o'clock, and a slot cap alone lets her take five an hour all afternoon, which is a supply problem she can see for herself. Two numbers, one check each, and both are settings (`AGENTS.md:50-53`).

One word: slot, day, or both.

---

## 4. The phases

### Phase 1. Privacy, at the database

**What ships.** One migration and one test file.

- The `home_kitchen` row in `vendor_types`, with its Arabic and English name, `is_active` true and a sort order after the four that exist (`supabase/migrations/0003_vendors.sql:2-10`, rows at `:15-19`). `vendors.type_code` already points at that table (`:23`). No table or column changes. On its own the row is inert: nothing selects it and no vendor has it yet.
- A security-definer helper, the same shape as `catalog_vendor_visible` (`supabase/migrations/0022_catalog_visibility.sql:12-19`), that answers whether a vendor hides its address.
- `branches_read` replaced (`supabase/migrations/0017_rls.sql:87` is `for select using (true)`): a branch row is readable unless its vendor hides its address, and then only by that vendor's staff and by an admin.
- `catalog_vendor_cards` returns null for `branch_address`, `branch_phones`, `lat`, `lon` and `distance_m` when the vendor hides its address (`supabase/migrations/0228_vendor_map_points.sql:43-44`, `:48-50`, values at `:128-140`). A null point already means "no pin" and the map leaves it out.
- `place_order` and `quote_cart` refuse a pickup order from a shop that hides its address, with a new code. The shape of a refusal is next door: `place_order:pickup_one_vendor` at `supabase/migrations/0166_place_order_options.sql:176-178`.
- SQL tests: a signed-in customer reads zero branch rows for a home kitchen and one for a restaurant; the card function returns nulls and no distance; a pickup order is refused; the rider's own read still returns her address. The repo's rule is that row level security is written and tested before any client reads it (`AGENTS.md`, Backend section).

**Where the address and the phones actually reach a customer today, all four, so the test can cover them:** the home list and the map (`supabase/migrations/0228_vendor_map_points.sql:128-140`, granted to `anon` at `:158`), the vendor page reading the branch row directly (`packages/catalog/lib/src/data/supabase_catalog_gateway.dart:82-88`, drawn at `packages/catalog/lib/src/presentation/widgets/vendor_info_card.dart:102-112`), the cart's Call and WhatsApp row (`packages/cart/lib/src/presentation/widgets/checkout_help_row.dart:55-67`), and search through the same card function. The policy closes the second and the function closes the other three.

**Depends on:** nothing.

**What each side sees afterwards.**
- Customer: nothing changes for a restaurant or a market. A home kitchen has a name, a photo, its items and its hours, and no address, no phone and no pin.
- Vendor: a mom reads her own branch because she is staff (`vendor_staff_read`, `supabase/migrations/0017_rls.sql:90`).
- Rider: unchanged. His card is a security-definer function (`supabase/migrations/0084_rider_order_functions.sql:33`) and still carries `branch_address` and `branch_phones` (`:42-43`) and the customer's phone (`:46`). He needs the door; the customer never gets it.
- Admin: unchanged, reads every branch.

**What is still missing at the end of it.** No mom can exist yet, and the type row alone cannot create one: the admin console's create form offers a fixed list of four types (`web/src/features/admin-vendors/domain/vendors.ts:13` and `:25`), so `home_kitchen` has to be added there, which is phase 7. Also missing: no chat, no Mart, no stock, no trust mark.

---

### Phase 2. Chat, one thread per vendor part

**What ships.** One migration, one test file, one panel in the customer app, one panel in the vendor dashboard.

The thread belongs to a vendor part, not to the order, because a part is what one shop sees and what one status closes (`order_parts`, `supabase/migrations/0006_orders.sql:37-62`).

- **The table.** `part_messages`: id, part_id (references `order_parts`, on delete cascade), sender_id (references `users`), sender_role, body (text, 1 to 500 characters, the same kind of technical guard the order note uses at `supabase/migrations/0166_place_order_options.sql:130`), created_at. No attachments, no edits, no soft delete: the only delete is the 48-hour one.
- **The send function.** `send_part_message(p_part_id, p_body)`, security definer, one way in.
  - The caller must be the order's customer, or staff of the part's vendor while the part is not held, or an admin. That is the same three-way test the read policies already use (`supabase/migrations/0025_part_hold_flag.sql:44-52`, `is_vendor_member` at `supabase/migrations/0023_indexes_and_policy_perf.sql:41-45`). Anyone else gets `part_chat:not_allowed`.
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
- **"The order finished", defined.** Every part of the order is at a terminal step (`status_steps.is_terminal`), and the finish time is the latest terminal `order_events.at` for that order (`order_events` is append-only, `supabase/migrations/0005_status.sql:66-70`). It is not `orders.derived_status`: that column returns `'placed'` for an order whose parts all ended but not all the same way (`supabase/migrations/0016_status_and_refusal_triggers.sql:19-35`). A finished part whose order still has a live part keeps its messages readable until the order itself finishes, which is what "48 hours after the order finishes" says.
- **The two screens.** A "message the shop" row on each part card on the tracking screen (`packages/orders/lib/src/presentation/widgets/tracking_part_card.dart` is one card per part), and a message count plus a panel on the vendor board card (`web/src/app/page.tsx`, the board in `web/src/features/orders`). Both read the same table.

**Depends on:** nothing.

**What each side sees afterwards.**
- Customer: one thread per shop in the order, opened from that shop's card. Read-only with a line saying why once the part is delivered, cancelled or rejected, and gone 48 hours after the whole order ends.
- Vendor: a count on the order card and a panel to answer in. The compose box says plainly that an address or a phone number will not go through, so nobody writes a message twice and wonders.
- Rider: nothing at all. He has no thread.
- Admin: reads any thread from the order screen, and cannot post.

**What is still missing at the end of it.** No push on a message (section 3, item 2), no pictures or voice notes, no unread count outside an open screen, and nothing in the thread survives the 48 hours, which is the point.

---

### Phase 3. The Mart, hidden, with the money recorded

**What ships.** One migration, one admin card, no app change.

- `vendors.is_hidden boolean not null default false`, written by an admin only. A column on the vendor row is technically available to any row, so it stays out of the vendor dashboard: no vendor can hide itself, and the flag is only ever set on the Mart. (The alternative is a small table holding the vendor id and the flag, at the cost of a join in both reads. The column with a comment and an admin-only write buys the same thing.)
- The filter in the two reads a customer reaches a shop through: `catalog_vendor_cards` (`supabase/migrations/0228_vendor_map_points.sql:152`, the same line that already skips `is_test`) and `search_dishes` (`supabase/migrations/0159_test_vendors.sql:188`). Those cover the list, the map, the shop page and search.
- `items.cost_price bigint`, in piasters, nullable, so what you paid per item has a home. Money is integer piasters only (`AGENTS.md:108`).
- A read for the margin card: per item, price minus cost, and the period's sales from `order_items` (the lines carry `unit_price` and `quantity`, `supabase/migrations/0006_orders.sql:77-80`). Say it plainly on the card that this is price against the cost you typed in, not against the cost of the exact units sold; the exact figure needs the purchase record from phase 4.
- The Mart's money settings: `commission_pct_override = 0` on the Mart (`supabase/migrations/0003_vendors.sql:36`, written by `admin_update_vendor` at `supabase/migrations/0055_admin_vendor_management.sql:33`) and the Mart kept out of `admin_settlement_accounts` (`supabase/migrations/0059_admin_riders_and_settlements.sql:149`), so its takings never mix with what vendors are owed.

**The page says what the shop is.** `vendors.notice_i18n jsonb` (the vendor row already has `description` at `supabase/migrations/0003_vendors.sql:27`, but nothing draws it: the page renders item descriptions only, `packages/catalog/lib/src/presentation/widgets/item_expanded_block.dart:90-93`). The notice is returned by `catalog_vendor_cards` and drawn under the shop's info card (`packages/catalog/lib/src/presentation/widgets/vendor_info_card.dart:85-112`) and as one line on the card, in both languages, set by an admin. The Mart's notice reads "packaged goods only, no fresh produce yet" until phase 9. That is the difference between a stated limit and a customer finding an empty aisle.

**How it is run.** Your own login is added as the Mart's staff by phone (`admin_assign_vendor_staff_by_phone`, `supabase/migrations/0055_admin_vendor_management.sql:104-119`), and you work the Mart from the vendor dashboard, which already lets a login choose between the stores it serves (`web/src/features/session/data/vendor-session-repository.ts:11-29`). No new screen. Mart screens in the admin console are the alternative you did not take (section 3, item 8), and they are more work, not different work.

**Hidden is not the same as unpublished.** The obvious way to hide a shop is `vendors.status = 'draft'` (`supabase/migrations/0003_vendors.sql:29`), and that also stops it selling: a vendor counts as sellable only when `status = 'active'` (`supabase/migrations/0165_place_order_lines_with_options.sql:51`) and `place_order` refuses otherwise (`supabase/migrations/0166_place_order_options.sql:149`). Draft is hidden and dead. The hidden flag is separate so the Mart is hidden and alive: it takes an order from anyone who has the link, and it goes public the moment you clear the flag.

**Depends on:** nothing. It ships while hidden, so no customer sees a half-built shop.

**What each side sees afterwards.**
- Customer: nothing at all until you clear the flag. Then a market with your items, in the list, the map and search, and one line on its page saying it is packaged goods only.
- Vendor: the Mart appears in your own store chooser and nowhere else.
- Rider: an ordinary shop with a pickup point (`supabase/migrations/0084_rider_order_functions.sql:42-44`).
- Admin: a row on `/admin/vendors` (`web/src/app/admin/vendors/page.tsx`, `admin_vendors_list` at `supabase/migrations/0055_admin_vendor_management.sql:121-141`) with the hidden flag beside its status, and the margin card.

**What is still missing at the end of it.** The Mart cannot count stock and cannot handle a missing item, so it is a shelf you can photograph and price, not yet a shop you can open. Weight is deferred (phase 9) and the page says so.

---

### Phase 4. Stock on the Mart's items, and the record of what you bought

**What ships.** One migration, one field and one button on the vendor dashboard, no app change beyond "sold out".

- `items.stock_qty int`, null by default. Null means "not counted", so every item in the system today keeps behaving exactly as it does now, and only the items you count are counted. `items` has no quantity of any kind today (`supabase/migrations/0004_catalog.sql:15-32`), and the only thing called stock is the sold-out switch, which the repo says in words is not stock (`supabase/migrations/0118_vendor_item_needs_preparation.sql:13-16`).
- `item_stock_movements`: item, change, unit cost (may be empty), note, who, when, append-only like the ledger (`supabase/migrations/0008_ledger.sql:22-24` blocks update and delete the same way). The count is the sum of the movements and `items.stock_qty` is kept in step in the same transaction.
- Why movements and not a bare number: you asked for what you bought and what you sold to be recorded. Sales are already recorded in `order_items`; purchases are recorded nowhere. A movement is the purchase, with its cost, and the count falls out of it.
- The check goes into `place_order_lines`, the one resolver the cart's quote and the order both read (`supabase/migrations/0165_place_order_lines_with_options.sql:35-60`), and the refusal into `place_order` as `place_order:out_of_stock`. If the check lived anywhere else the cart could show one thing and the order charge another, which the repo already treats as a defect (`supabase/migrations/0079_quote_cart.sql:1-10`).
- The count comes down inside `place_order` with a row lock on the item, so two customers cannot take the last bag, and goes back up on the three paths that undo an order: a customer cancel (`supabase/migrations/0120_cancel_window_survives_auto_accept.sql:106-107`), a refusal (`supabase/migrations/0065_admin_record_refusal.sql:80-81`), and a vendor reject, which writes the event but stamps no lines (`supabase/migrations/0058_vendor_actions_and_history.sql:197`), so that restore has to read the part's status and not `cancelled_at`. Each path gets its own test.
- At zero the item goes sold out through the same writer the switch uses (`set_item_availability`, `supabase/migrations/0052_vendor_menu.sql:66`), so there is one switch and not two (section 3, item 7). A purchase that brings the count back above zero turns it on again.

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
- The customer is told, and the push for it is decided (section 3, item 6).

**Depends on:** phase 4 in practice, because a shop that cannot count runs out without knowing.

**What each side sees afterwards.**
- Customer: the line is marked out, then it is gone and the total is lower before the rider arrives.
- Vendor: a "ran out" control on each line of an order, and the bill fixes itself.
- Rider: a smaller amount to collect, on the card he already reads.
- Admin: the same change on the order screen, with the reason.

**What is still missing at the end of it.** No substitution, no partial refund of any kind (there is nothing to refund, the cash was never taken), and no note to the customer per item.

---

### Phase 6. Scheduled ordering, 30 minutes minimum

**Why it sits here and not later.** A mom cannot cook through a rush, and you said so: "the moms can't cook many orders in one hour in rush our for foreigner students in ramadan so schedule order on moms okay but not less than 30 min at least". So scheduled ordering is not a convenience for a home kitchen, it is what makes one usable, and phase 7 depends on this phase.

**What already exists, so this is a build and not a design.** `orders.scheduled_for` (`supabase/migrations/0006_orders.sql:11`, indexed at `supabase/migrations/0012_indexes.sql:7`), `order_parts.release_at` (`supabase/migrations/0006_orders.sql:54`), and `place_order` writing `now()` with a comment that says exactly what is missing (`supabase/migrations/0166_place_order_options.sql:284-286`). Four settings are seeded and read by nothing: `scheduled_min_lead_min` 60, `scheduled_dispatch_lead_min` 30, `scheduled_free_cancel_before_min` 60, `scheduled_vendor_release_min` 60 (`supabase/migrations/0010_settings.sql:71-74`). `vendors.supports_scheduled` exists and nothing reads it (`supabase/migrations/0003_vendors.sql:34`). The rules are agreed (`docs/rules-v1.md:204-211`) and the server shape and the screen are written (`docs/design/vendor-weight-and-scheduled-note.md`, section 2).

**What ships.**

- **The floor, in one place.** `scheduled_min_lead_min` changes from 60 to 30, because that is your number and a business value is a setting and not a constant (`AGENTS.md:50-53`). The floor is not a constant in the app and not a second rule in the server: it is the same setting both read.
- **One function answers the slots, and two callers read it.** `order_slots(p_vendor_id, p_date)` returns the slots a customer may pick for that shop that day: the shop's open hours for the day, minus anything closer than the floor, minus slots already full, in Cairo time. The cart renders exactly that list, and `place_order` re-checks the chosen `scheduled_for` against the same function and refuses with `place_order:slot_unavailable`. The app never computes a slot itself. That is the same rule that keeps the cart's price and the order's charge the same (`supabase/migrations/0079_quote_cart.sql:1-10`): one function answers, the other checks, and there is no second opinion to disagree with.
- **The order carries the slot.** `place_order` writes `scheduled_for` and `release_at`, the alert and dispatch clocks count back from `release_at` using the settings that already exist, and a scheduled part does not sit in the live columns before its release (the board bucket in `docs/design/vendor-weight-and-scheduled-note.md`, section 2).
- **The vendor board gets a Scheduled tab**, with the slot printed on the card and no accept countdown, because there is nothing to race.
- **The customer app gets a slot picker at checkout** and the order screen shows the slot instead of an estimate.
- **Capacity.** A shop can cap how many orders one slot takes. Null means no cap, so every restaurant and the Mart behave exactly as they do today. A home kitchen must have a cap before it can go live.
- **A home kitchen never takes a "now" order.** Its earliest slot is the floor, and the picker is the only way to order from her. That is what makes "she cannot cook ten orders at one o'clock" true by construction rather than by hope.

**The three questions in the written design, settled or defaulted.** A slot when the shop is closed is not offered, because the list is built from the shop's hours, and `docs/rules-v1.md:207` already says the time cannot be chosen. `scheduled_vendor_release_min` stays 60, a setting. The shop cannot start early: the slot is the promise, and starting early is how a bag goes cold.

**The one question left inside this phase: capacity, per slot or per day** (section 3). Recommend per slot, with the day count beside it as a second setting, because a day cap alone still lets ten orders land at one o'clock.

**Depends on:** nothing.

**What each side sees afterwards.**
- Customer: picks a time later today and sees it on the order; from a home kitchen there is no "now" button at all.
- Vendor: a Scheduled tab, the slot on the card, an alert that starts before the slot, and a cap that stops a slot filling past what the kitchen can cook.
- Rider: the order reaches him 30 minutes before the slot, not when it was placed (`scheduled_dispatch_lead_min`).
- Admin: the slot on the order and four settings that finally mean something.

**What is still missing at the end of it.** Multi-day scheduling, recurring menus, and a vendor moving a slot herself.

---

### Phase 7. Home kitchens live

**What ships.** One migration and one line of copy. The type and the privacy rule shipped in phase 1; this is the phase that lets a mom use them.

- One mom per order. A new check in `place_order` and `quote_cart`: a cart may hold any mix, but not two home kitchens. A new refusal code, and it sits beside the one that already counts vendors (`place_order:too_many_vendors`, `supabase/migrations/0166_place_order_options.sql:171-175`). Today the cart holds three vendors (`supabase/migrations/0160_multi_vendor_cart_on.sql:1-15`) and the app already asks before a second one (`supabase/migrations/0158_one_vendor_per_cart.sql:1-20`), so the prompt exists and only the reason changes.
- Delivery only, which phase 1 already refuses at the server.
- The type appears in the admin console's create form, which today offers a fixed list of four (`web/src/features/admin-vendors/domain/vendors.ts:13` and `:25`). One line, and it is the line that decides whether a mom can be created at all.
- Onboarding, unchanged from the way any shop is created: an admin creates the vendor with the type and its one branch (`admin_create_vendor`, `supabase/migrations/0055_admin_vendor_management.sql:6-31`), then adds her phone as staff (`:104-119`). There is no vendor self sign-up: the rider side has one (`supabase/migrations/0204_role_codes.sql`, `0205_rider_self_signup_switch.sql`) and the vendor side does not.
- The copy for a second mom, in both languages, in the same table the other checkout refusals use (`packages/cart/lib/src/presentation/checkout_failure_text.dart:20-58`, plus the ARB files).
- No "now" order from a mom: the slot picker from phase 6 is the only way to order from her, and `place_order` refuses an immediate order for a home kitchen part with its own code. Her capacity cap is required, not optional, so she cannot be given a slot she cannot cook.

**Depends on:** phase 1 and phase 6. In practice, do not onboard a real mom before phase 8 either.

**What each side sees afterwards.**
- Customer: a mom is found in the list and in search like a shop, ordered like a shop, picked as a time rather than "now", and cannot be combined with another mom in one cart. A mom and the Mart in one order is fine.
- Vendor: she signs in to the dashboard from a phone browser, which the dashboard is built for (`web/src/features/pwa`), sets her items, and sees an ordinary order.
- Rider: nothing. She taps that it is prepared, he sees it and delivers it, and he has her door.
- Admin: creates her, adds her phone, and sees her like any shop.

**What is still missing at the end of it.** No trust mark until phase 8, no self sign-up (which stays out on purpose), and no way for her to see her own slots filling up beyond the cap refusing an order.

---

### Phase 8. The trust mark

**What ships.** One migration, one toggle, one badge.

- `vendors.trust_checked_at` and `trust_checked_by`, written by one admin function, and `is_verified` added to what `catalog_vendor_cards` returns (`supabase/migrations/0228_vendor_map_points.sql:24-50` is where the returned columns are declared) so the card and the page can draw a badge without a second read.
- The badge on the shop card and on her page, in both languages.
- The toggle on `/admin/vendors` (`web/src/app/admin/vendors/page.tsx`), next to the hidden flag from phase 3.
- By hand at first, which is what the one operator doing this seriously does: she sends a video, you watch it, you tick a list, you set the flag. Homakl puts it on its own front page: "Every kitchen is verified on video. Before a cook can sell, they record a walkthrough of their kitchen. Our team reviews it. Verified kitchens carry a badge you can see" (https://homakl.com/). No new screen is needed to start, and a form is a later refinement.

**Depends on:** phase 7.

**What each side sees afterwards.**
- Customer: a badge on a kitchen that has been watched, and nothing on one that has not.
- Vendor: the badge on her own page, and what she has to do to get it.
- Rider: nothing.
- Admin: a toggle and who ticked it.

**What is still missing at the end of it.** A structured checklist with a record per answer, photo review, and anything that would let the badge be checked by anyone but you.

---

### Phase 9. Selling by weight, deferred

**Deferred by your answer, not deleted.** The Mart opens with packaged goods only and says so on its page (phase 3). This phase is what turns that line off.

**What ships when you say go.** One migration, one vendor sheet, and three app changes that already have a written design.

The rule is agreed (`docs/rules-v1.md:222-228`) and the server shape and the screen are written down (`docs/design/vendor-weight-and-scheduled-note.md`, section 1). What is missing is the build.

- `vendor_finalize_weight(p_part_id, p_lines)` as the design note describes: vendor member, part not held, part at accepted or preparing, one `order_item_price_events` row per line (`supabase/migrations/0006_orders.sql:95-104`, append-only), the line total recomputed at `price_per_kg * grams / 1000` rounded half up, then the part and the order totals, then the promo split. No ledger entry here: the ledger is written at delivery and reads the final totals.
- The customer app stops dropping weight items (`packages/catalog/lib/src/data/catalog_mapper.dart:83-93`) and shows the weight options that already exist as a table (`weight_options`, `supabase/migrations/0004_catalog.sql:51-58`).
- `place_order` stops refusing (`supabase/migrations/0166_place_order_options.sql:146`) and prices the estimate from the chosen grams.
- The refusal line for a weight item already exists in both languages and stops being needed (`packages/cart/lib/src/presentation/checkout_failure_text.dart:44`).
- The Mart's notice loses its "packaged goods only" line.

**Depends on:** phase 3, and on nothing else in this plan.

**What each side sees afterwards.**
- Customer: picks 125 g, 250 g, 500 g or 1 kg, sees an estimate, and sees the final price before delivery with a push.
- Vendor: a "confirm weight" sheet on the preparing card, a grams field per line, and the new total under it.
- Rider: the updated amount to collect, on the card he already reads.
- Admin: the final total on the order, with the estimate beside it.

**What is still missing at the end of it.** Nothing about weight itself. The two choices inside it are decided (weight confirmed after accepting, no band, a push with the final price).

---

## 5. What is out of scope

- **Substitution.** A missing item is cancelled, not replaced (decided, section 3 item 5, and phase 5).
- **A wallet, a card, or a refund.** Cash on delivery only (`AGENTS.md:57`). A cancelled line lowers the bill before the rider collects; nothing is credited.
- **Low-stock warnings, automatic reordering, supplier invoices, expenses.** The purchase record is the whole of the cost side.
- **A count per variant.** Phase 4 says why, and says what to do instead.
- **Mom self sign-up.** Vendors are admin-created; that does not change here.
- **Photo review and a structured kitchen checklist.** Phase 8 starts with a video and a flag.
- **Any change to the rider flow, the delivery fee, or how a part's status is set.** The fee stays one amount on the order, never split per shop (`docs/rules-v1.md:26`), and the steps stay a configuration table (`AGENTS.md:90`).
- **The licence question.** Egypt has no home-kitchen licence, and food inspection moved to NFSA on 1 January 2026 (https://en.amwalalghad.com/egypts-nfsa-now-oversees-local-food-market-starting-1-january/). What a mom signs, what you check before she goes live and what you say to a customer is a decision and a page, not code, and it is not in this plan.
- **Dark stores, a 15-minute promise, a subscription, own-brand lines, ad tech, a picker app.** Every one of those needs a city of millions, and the Cairo study says why they are not the thing to copy (https://theconsultantsmea.com/insights/online-grocery-delivery-greater-cairo-2026).
- **Chat attachments, voice notes, read receipts, editing a message.** Text only, one way, then gone.
- **A push for a chat message** (decided: no, at first). A cancelled line does push (section 3, item 6).
- **An immediate order from a home kitchen.** She takes scheduled orders only, with 30 minutes as the floor.
- **Multi-day scheduling, recurring menus, and a vendor moving her own slot.** Phase 6 is same-day only, which is what the agreed rules say (`docs/rules-v1.md:205-206`).

---

## 6. What I could not verify

- **Anything about the live database.** I read the repo at `0cb7de8` and nothing else. No migration, no project, no data was touched, and every "today" in this document means "at that commit".
- **Whether NFSA would treat a home kitchen as licensable at all.** The sources show no home-kitchen category and a proposal asking for one to be invented (https://egyptforum.gov.eg/proposals/11927), which is evidence of absence, not a ruling. This is a lawyer's answer and it may differ by governorate.
- **Whether the Mart itself needs a food-handling licence.** Same reason, and it depends on what you sell.
- **Whether talabat has home cooks in Egypt.** I found its home-cook route only in Ras Al Khaimah, and its own listing says features vary by country.
- **Breadfast's current product count and store count.** The 6,000 to 7,000 figure per fulfilment centre is Sacra's, not the company's.
- **The two competitor claims I re-checked today, and the rest I did not.** I re-fetched https://homakl.com/ (the video verification and the badge are on its front page, quoted in phase 8) and https://theconsultantsmea.com/insights/online-grocery-delivery-greater-cairo-2026 (the out-of-stock numbers: 2% to 4% for the dark stores, 12% to 22% for the supermarket apps, 8% for talabat mart). The rest of the competitor picture in `docs/research-competitive-gaps.md` I read but did not re-fetch, and its URLs are still the ones to check.
- **How the vendor dashboard actually behaves on a phone browser for a mom.** The PWA feature exists in the code (`web/src/features/pwa`) and I did not run it. If it is bad on a phone, phase 7 needs a screen before a mom is onboarded, and that would be a real addition to the plan.
- **Whether 48 hours is long enough for a real dispute.** I found nothing on how long a customer takes to complain about a grocery order in Egypt, and you decided it anyway: 48 hours, then gone (section 3, item 3).

---

## 7. What happens next

Your answers become rows in `docs/decisions-log.md` with the date and your words, the way every other decision in this repo is recorded. A rule that changes behaviour goes into `docs/rules-v1.md`, and anything left open goes into `docs/open-items.md`. Each phase above is then its own migration and its own pull request, in this order, with its own tests, and phase 1 goes first because it is the only one that cannot be undone after a customer has seen an address.
