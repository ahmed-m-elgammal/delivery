# Plan: Marketak Mart and Home Kitchen

Written 20 Dec 2026 against `main` at commit `c08fc63` (19 Dec 2026, 229 migrations in `supabase/migrations`). Every claim below was checked in the repo at that commit and names the file and line. Nothing here is built. This document is a plan and it changes no code.

---

## 1. What you asked for, in your words

Two things that look alike and are not.

**Marketak Mart is yours.** You buy the goods and you sell them. What has to be recorded is what you bought and what you sold, plus the delivery fee, and the delivery fee keeps working exactly as the system already does with no change. The Mart is run by you as admin and nobody else. It appears in the admin dashboard. A hidden flag sits on the Mart and only the Mart, not a general vendor feature. You control it, add to it, and hide it from customers for now. As admin you put stock on your own items (a thousand of rice). And you set how many of an item may be sold in one order.

**Home food is a new kind of shop.** One new store type, Home Kitchen, الأكل البيتي, and every mom sits under it like a vendor. Nothing else in the system learns they are different. A customer can never see a mom's data: only the name she chose, her photo, and her item data. The rider flow is untouched: she taps that it has been prepared, the rider sees it and delivers it. And one order cannot contain two moms.

**One thing is not yours alone.** Any vendor can cap an item per order (fish, three in one order). That is a general vendor capability, not a Mart one. What happens when a customer goes past the cap is deferred. You said "not right now", so this plan does not design it.

---

## 2. What I found that does not match the model

Five things. Read this part first, because two of them change the order the work has to be done in.

### 2.1 A customer can read a mom's home address and phone today

This is the one that cannot wait. In the repo as it stands:

- **Every branch row is readable by anyone, guests included.** `supabase/migrations/0017_rls.sql:87` is `create policy branches_read on vendor_branches for select using (true)`. A branch row holds `name`, `address`, `address_i18n`, `phones` and `location` (`0003_vendors.sql:44-55`).
- **The home list hands the branch's address, phones and map point to the app, with no login required.** `catalog_vendor_cards` returns `branch_address`, `branch_phones`, `lat`, `lon` and `distance_m` (`0228_vendor_map_points.sql:42-44`, values at `:127-139`), and the function is granted to `anon` at the end of that file.
- **The vendor page reads the branch row directly** for the address and the phones the page shows (`packages/catalog/lib/src/data/supabase_catalog_gateway.dart:82-88`), and the card model carries `branchAddress`, `branchPhones`, `latitude`, `longitude` onto every card (`packages/catalog/lib/src/domain/vendor.dart:96-130`).
- **The map draws a pin from the same point** (`packages/catalog/lib/src/data/supabase_catalog_repository.dart:35-44`).

So if a mom is a vendor today, her home address, her phone numbers and a pin on her house are on every customer's phone. Her login itself is safe (`users_self` at `0017_rls.sql:77`, `vendor_staff_read` at `:90`). It is the branch row that leaks.

### 2.2 You cannot hide the Mart by leaving it unpublished

The obvious way to hide a shop is `vendors.status = 'draft'` (`0003_vendors.sql:29`). That also stops it selling: `place_order_lines` counts a vendor as sellable only when `v.status = 'active'` (`0165_place_order_lines_with_options.sql:51`), and `place_order` refuses the order with `place_order:vendor_unavailable` (`0166_place_order_options.sql:149`). Draft is hidden and dead. You asked for hidden and fully yours, so the hidden flag has to be its own thing.

### 2.3 The admin dashboard has no menu or item screen

An admin can already read and change any vendor's menu, because every menu function accepts `is_admin()` as well as the vendor's own staff (`0052_vendor_menu.sql:39` and `:78`, `0118_vendor_item_needs_preparation.sql:47`, `0171_vendor_item_options_submit.sql:35`, `0152_vendor_menu_pending_category.sql:39`). But the screens are the vendor dashboard (`web/src/app/menu/`), and the admin dashboard's only menu write is approving or rejecting a vendor's queued edit (`web/src/features/menu-approvals/data/menu-approvals-repository.ts:45-49`, functions `0032_approve_item_edit.sql`, `0170_approve_item_edit_photo.sql`). There is no admin screen that creates an item.

A vendor also cannot go live without a staff login and an open branch (`0055_admin_vendor_management.sql:59-79`), and staff are added by phone or user id (`:81-119`). So "run by him as admin and nobody else" has two possible shapes, and you should pick one: your own admin login added as the Mart's staff and the Mart run from the vendor dashboard (no code), or new Mart screens built into the admin dashboard (code).

### 2.4 Nothing counts stock anywhere

`items` has `is_available`, `needs_preparation`, `sold_by_weight` and `attributes`, and no count (`0004_catalog.sql:15-32`). `item_variants` has `is_available` too (`:36-45`). The only thing called stock in the repo is the sold-out switch, `set_item_availability` (`0052_vendor_menu.sql:1-10`), and `0118_vendor_item_needs_preparation.sql:13-16` says it plainly: "Stock stays the one instant switch (0052), and this is not stock." A thousand of rice has nowhere to live today.

### 2.5 Nothing caps an item per order, and nothing stops two moms in one cart

The only quantity limit anywhere is a technical guard of 1 to 100 per line and 200 lines per order, written as "a technical guard, not a business limit" (`0035_place_order.sql:107-118`, kept in the current `place_order` at `0166_place_order_options.sql:104-127`). No column, no setting, no function reads a per-item cap.

The cart is multi-vendor and on: `multi_vendor_cart_enabled` is true (`0160_multi_vendor_cart_on.sql`), `max_vendors_per_cart` is 3 (`0160:13`, rows at `0049_admin_settings.sql:43-44`), one order holds one part per vendor (`0006_orders.sql:37-62`), and `place_order` refuses only a fourth vendor (`0166:171-175`). Two moms in one order is allowed today.

---

## 3. The work, in this order

The order is chosen by what cannot be undone and by what other steps sit on.

### Step 1. The Home Kitchen type, and the privacy rule that goes with it

The type and the privacy rule ship together. A type with no rule is a leak waiting for its first mom.

**Schema and migrations.** One row in `vendor_types`: code `home_food_made` (the code the app already ships, so the kind gets its own label, subtitle and badge from the first day; `home_kitchen` is accepted as an alias and reads the same card), name in Arabic and English, `is_active` true, a sort order after the four that exist (`0003_vendors.sql:2-10`, seeded rows `:15-19`). No table or column changes. `vendors.type_code` already points at this table (`:23`).

**Database functions and policies.** This is where the mom rule lives or dies.
- Replace the open branch policy (`0017_rls.sql:87`) with one that hides a branch row whose vendor is a home kitchen, except from that vendor's own staff and from an admin. A small security definer helper, the same pattern as `catalog_vendor_visible` (`0022_catalog_visibility.sql:12-19`), keeps the policy expression simple.
- Return null for `branch_address`, `branch_phones`, `lat`, `lon` and `distance_m` in `catalog_vendor_cards` when the vendor is a home kitchen (`0228:42-44` and `:127-139`). A null point already means "not a pin" and is left off the map, which the card model documents (`vendor.dart:118-130`).
- A SQL test in `supabase/tests` (164 files today) that a signed-in customer reads zero branch rows for a home kitchen and one for a normal vendor. The repo rule is that row level security is written and tested before any client reads it (`AGENTS.md`, backend section).

Because the rule sits on the table and the function, and not on a screen, a screen written next month cannot leak her. That is the difference between "we hid it in the app" and "the database will not say it".

**Customer app.** Nothing to build. The card and the page render what comes back, and a null address already renders as nothing.

**Vendor dashboard.** Nothing new. A mom signs in like any vendor and sets her items; she reads her own branch because she is staff.

**Rider app.** Nothing. The rider card reads the branch through a security definer function (`0084_rider_order_functions.sql:33`, fields at `:42-44`), so the new policy does not touch it and the rider still gets her address and phone to collect the food. This is deliberate: the rider must have it, the customer must not.

**Admin dashboard.** Nothing. An admin reads every branch as today.

**Impact.** Customers: a home kitchen has no pin on the map and no address or phone on its page. Its name, photo and items are all they get. Moms: found in the list and in search like a shop. Riders: unchanged, and still get the door. Admin: unchanged. Nothing else in the app changes appearance.

One side effect worth knowing: the home screen's browse tiles are a fixed list that names `restaurant` and `market`/`supermarket`/`store` (`packages/catalog/lib/src/domain/home_category.dart:8-13`). A `home_kitchen` code matches none of them, so no new tile appears by itself. Moms still appear in the general list and in search.

### Step 2. The Mart as your own vendor, with its own hidden flag

**Schema and migrations.** One new column `vendors.is_hidden boolean not null default false`, plus the filter in the two reads a customer reaches a vendor through: `catalog_vendor_cards` (`0228:152`, the same line that already skips `is_test`) and `search_dishes` (`0159_test_vendors.sql:187-188`). Those two cover the list, the map, the vendor page and search.

You said the flag is on the Mart and only the Mart. A column on the vendor row is technically available to any row, so the plan keeps it out of the vendor dashboard: only an admin can set it. No vendor can hide itself, and the flag is only ever set on the Mart. If you would rather it were impossible to set on anything else, the alternative is a small `mart` table holding the vendor id and the flag, at the cost of one more join in both reads. My recommendation is the column with the comment on it, because the join buys nothing a comment and an admin-only write do not.

**Database functions and policies.** Nothing else. Selling does not depend on the flag, only on `status = 'active'` (`0165:51`), so a hidden Mart still takes orders from anyone who has the link, and goes fully public the moment you clear the flag.

**Customer app.** Nothing. The Mart is simply absent from every list until you unhide it.

**Vendor dashboard.** The Mart is set up there if you choose the "your login as staff" shape (see below).

**Rider app.** Nothing. To a rider the Mart is an ordinary vendor with a pickup point.

**Admin dashboard.** A new vendor row in `/admin/vendors` (`web/src/app/admin/vendors/page.tsx`, `admin_vendors_list` at `0055:121-141`), with the hidden flag shown beside its status.

**How you run it.** Two shapes, and this is one of the open questions:
- (a) You create the Mart as a vendor with type `market`, one branch with its address and hours, and add your own admin login as its staff by phone (`admin_assign_vendor_staff_by_phone`, `0055:104-119`). Then you work the Mart from the vendor dashboard. No code. Friction: your own price edits would queue for approval and you would approve them yourself in `/admin/approvals`.
- (b) The Mart gets its own item and stock screens inside the admin dashboard. More work, and every rule behind those screens already exists.

**Money.** An order from the Mart is an ordinary order. The delivery fee is one amount on the order and is never split per vendor (`docs/rules-v1.md` Q5), so an order from the Mart alone pays the flat base and nothing changes, exactly as you said. The part that is not automatic is commission: `place_order` writes `commission_pct` and `vendor_payable` against the vendor (`0006_orders.sql:50-52`) onto a vendor ledger account (`0008_ledger.sql:6`), which for the Mart means you paying yourself, and the settlements screen would list the Mart as a vendor owed money. My recommendation is `commission_pct_override = 0` on the Mart (`0055:33-56` stores it) and the Mart kept out of settlements, so its takings never mix with what vendors are owed.

**Impact.** Customers: nothing until you unhide it, then a market with your items. Vendors: nothing. Riders: nothing. Admin: one more vendor row and one flag to watch.

### Step 3. Stock on your items, and the record of what you bought

**Schema and migrations.** Two things:
- `items.stock_qty int` and null by default. Null means "not tracked", so every item in the system today keeps behaving exactly as it does now, and only the items you count are counted.
- `item_stock_movements`: item, change, unit cost (may be empty), note, who, when. The count is the sum of the movements, and `items.stock_qty` is kept in step in the same transaction.

Why movements and not just a number: you said what you need recorded is what you bought and what you sold. Sales are already recorded, in `order_items`. Purchases are recorded nowhere. A movement row is the purchase, with its cost, and the count falls out of it. It also matches the way this repo already records money, as an append-only ledger (`AGENTS.md`, backend section).

**Database functions and policies.** The check goes into `place_order_lines`, the one resolver both the cart's quote and the order use (`0165:35-60`), and `place_order` refuses with a new code. If the check is anywhere else, the cart can show one thing and the order charge another, which the repo already treats as a defect (`0079_quote_cart.sql:1-10`). The count comes down inside `place_order` with a row lock, so two customers cannot take the last bag, and goes back up on the paths that undo an order: a customer cancel, a vendor reject, a refusal. Each of those paths exists and each needs its own restore line and test.

**Customer app.** The item payload gains the count, or at least "sold out" derived from it (`itemColumns`, `supabase_catalog_gateway.dart:20-26`). The phone does not need the number, only whether the item can be bought.

**Vendor dashboard.** A stock field on the item, beside the sold-out switch, and a way to add a purchase.

**Admin dashboard.** The same two things for the Mart, on the same screen if you take shape (a) above.

**Rider app.** Nothing. An order that exists has already had its stock taken.

**Impact.** Customers see an item stop being buyable when the count reaches zero, and a checkout that cannot be filled is refused at checkout instead of after. Vendors who never set a count are untouched. Admin gets a purchase record per item and a count that matches it.

One decision inside this step: when the count hits zero, does the item go sold out by itself, or does the count only refuse the order and leave the switch alone? Two switches that can disagree is the worse answer.

### Step 4. A per-item cap per order, for any vendor

**Schema and migrations.** `items.max_per_order int`, null by default. On the item, not the variant, because you said an item per order and fish three means three fish.

**Database functions and policies.** The cap is read in `place_order_lines` (`0165`), refused in `place_order` with a new code such as `place_order:over_item_limit`, and refused in the same way in `quote_cart` (`0079`) so the price the cart shows and the price the order charges stay the same.

**Customer app.** The stepper already takes a maximum (`packages/shared_ui/lib/src/widgets/quantity_stepper.dart:15-16` and `:36`), so the customer cannot add a fourth fish in the first place, and the refusal needs one line in Arabic and English (`packages/cart/lib/src/presentation/checkout_failure_text.dart:20-58`, plus the ARB files).

**Vendor dashboard.** A "most per order" field on the item edit screen (`web/src/app/menu/edit/page.tsx`). Under the current rule every vendor menu edit except the photo and the sold-out switch waits for admin approval (`AGENTS.md` Rule 6), so this field joins that queue, and the admin screen that already approves edits shows the proposed cap.

**Admin dashboard.** The same field on the Mart's items, and the cap visible on the approval screen.

**Rider app.** Nothing.

**Impact.** Customers stop at the cap and are told why. Vendors can set it. The Mart has it too. Admin approves vendor changes. Nothing happens beyond the cap, because that is deferred: the customer simply cannot add more.

### Step 5. One mom per order

**Database functions and policies.** A new check in `place_order` and `quote_cart`: a cart may hold any mix, but not two home kitchens. A new refusal code, for example `place_order:one_home_kitchen`.

**Customer app.** The same place that already asks before a second vendor (`0158_one_vendor_per_cart.sql:11` describes that prompt) says why a second mom cannot be added, and offers to start a new cart. The refusal line goes in the same text table as step 4.

**Vendor dashboard, rider app, admin dashboard.** Nothing. A mom sees an ordinary order.

**Impact.** Customers can put a mom and the Mart or a restaurant in one order, and cannot put two moms in one. Everyone else sees nothing different.

### Step 6. Onboarding a mom

Vendors are created by an admin (`admin_create_vendor`, `0055:6-31`) and given a login by phone (`0055:104-119`). There is no vendor self sign-up; the rider side has one (`0204_role_codes.sql`, `0205_rider_self_signup_switch.sql`), the vendor side does not.

**Impact.** Admin creates the vendor with type `home_kitchen`, adds her one branch with her address and hours, and adds her phone as staff. She signs in to the vendor dashboard and adds her items. Customers see her once she is active. No new screen is needed for this, which is why it is last: it is the existing admin flow with one new type.

---

## 4. Open questions

Each one is answerable with a word. My recommendation and the reason are beside it.

1. **Mart commission: zero, and out of settlements?** Recommend yes. You are both sides of that order, and a commission line between you is noise on the money screens.
2. **Mart menu edits: through the approval queue, or live?** Recommend live for the Mart. The queue exists to stop a vendor changing prices behind your back, and that cannot happen to you. This is an exception to the rule in `AGENTS.md` Rule 6, so it is your call.
3. **When stock hits zero, does the item go sold out by itself?** Recommend yes. One rule, nothing to forget.
4. **Does a vendor's cap go through approval, or live like sold-out?** Recommend approval. A cap decides what a customer can buy, and the queue already exists.
5. **Home kitchens delivery only, no pickup?** Recommend yes. Pickup would hand a customer a collection address, which is the one thing her page is built not to show.
6. **A browse tile on the home screen for Home Kitchen?** Recommend no tile at first. The tiles are a fixed list (`home_category.dart:8-13`) and a new one is a design decision; she is still in the list and in search.
7. **Does the purchase record keep the cost per unit?** Recommend yes. What you bought without a price is not a money record.
8. **Does the Mart appear in settlements at all?** Recommend no. Its takings stay in the order and the ledger, out of the vendor payouts screen.

---

## 5. What is not in this plan

- **What happens when a customer goes past a cap.** Deferred in your words ("not right now"). No confirmation step, no top-up, no upsell. The customer is stopped and told.
- **Stock alerts, low stock warnings, automatic reordering.** Not asked for.
- **Mom self sign-up.** Vendors are admin-created today and this plan keeps that.
- **Any change to the rider flow.** She taps prepared, the rider sees it, delivers it. Untouched.
- **Any change to the delivery fee.** Flat or per distance, one amount on the order, no split per vendor.
- **Cost accounting beyond the purchase record.** No profit reports, no supplier invoices, no expenses.
- **Hiding the test kitchens.** That is a different flag that already exists (`vendors.is_test`, `0159_test_vendors.sql:21-22`) and a separate open item.
- **Cash on delivery, the four sides rule, and every other product rule in `AGENTS.md`.** Unchanged.

---

## 6. What happens after you answer

Each answer becomes one row in `docs/decisions-log.md` with the date and your words, the way every other decision in this repo is recorded. A rule that changes behaviour goes into `docs/rules-v1.md`. Whatever stays open goes into `docs/open-items.md`. Each step above is then its own migration and its own PR, in this order, with its own tests, and the privacy step goes first because it is the only one that cannot be undone after a customer has seen an address.
