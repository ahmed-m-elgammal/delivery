# Marketak (ماركتك) database schema v1 (Postgres on Supabase)

Status: built. The tables below are in `supabase/migrations`, one change per file, applied in order, and `supabase/tests` covers them. This file describes the schema as it stands and stays the design record: where this page and a migration disagree the migration is right and this page is corrected to it, and where a column exists and nothing writes or reads it, the entry says so, because a column nobody uses reads like a feature that works. Source of truth for product behavior is `docs/spec-v3.1.md`. Tags: AGREED = Ali said it. MY PICK = proposal, Ali can change it. OPEN = needs Ali. Task numbers refer to `tasks.md`.

## 0. Design decisions

1. **One generic vendor entity [AGREED, Ali 3 Dec 2026].** Restaurants, markets, supermarkets, non-prescription stores, pharmacies and any future kind are rows in the same `vendors` table. The kind is data: `vendors.type_code` points to `vendor_types`. Adding a vendor type is an insert, never a new table or migration.
2. **One flexible catalog.** Every vendor type uses the same `items`, `item_variants`, `option_groups`, `options` and `weight_options` tables. A restaurant uses variants and extras. A market uses weight options. The same item can have both. Type-specific extras (brand, pack size, recipe text) go in `items.attributes` (jsonb), checked against a JSON schema stored on the vendor type. A pharmacy is a vendor kind like any other and uses these same tables; it has no shape of its own, and no medicine is listed under any kind (spec: no medicine; the kind is row 0341).
3. **Status is data [AGREED].** Steps live in `status_flows` and `status_steps`. Every change is a row in `order_events` (append only). Order status is derived from the parts.
4. **Money is integer piasters (bigint), applied once at the end of each calculation. Delivery fee rounding: down by default, up as a dashboard setting `delivery_fee_rounding` [AGREED, Ali]. Rounding of all other money is nearest, half up [AGREED, Ali 51938736].** Never floats.
5. **Snapshots.** Orders copy names, prices, fees, settings and fee formula at order time, so later edits never change old orders.
6. **Append-only where money or history matters:** `order_events`, `ledger_entries`, `settings_history`, `order_item_price_events`, `audit_log`. Corrections are new rows.
7. **Languages.** User-facing text columns are jsonb `{"ar": "...", "en": "..."}` [MY PICK]. Adding a third language needs no migration.
8. **Ids** are uuid. All timestamps are `timestamptz` stored in UTC and rendered in the device's timezone: the customer app shows the phone's own clock, so a user travelling sees their local time, and every current user is in Cairo, so it reads Cairo time. "Same day" for scheduled orders is judged in Africa/Cairo.
9. **Geo** uses PostGIS `geography(Point, 4326)` [MY PICK]. Distance is straight line times the `distance_factor` setting (1.3) [AGREED].
10. Naming: snake_case, plural table names, `created_at` and `updated_at` on every table unless noted.

## 1. People and roles (tasks 0.9, 0.12, 2.1, 2.2, 3.6)

**users**: `id` (uuid, equals the auth user id), `auth_provider` (google, apple, or email: email is for the dashboards' staff sign-in, never for a customer), `display_name`, `email`, `phone`, `locale` (ar or en), `profile_complete` (bool, set by server when name, phone and a default address exist), `refusal_count` int, `is_flagged` bool, `is_blocked` bool, `deleted_at`.
The row is created by a trigger on the auth user and repaired on every sign-in, so an account that existed before the trigger still gets one. A guest (an anonymous sign-in) gets no row, because a guest browses and cannot order.
Delete account anonymizes personal fields and keeps order rows for accounting [MY PICK, matches the profile wireframe].

**user_roles**: `user_id`, `role` (customer, rider, vendor_staff, admin), `status` (requested, approved, rejected, revoked), `requested_at`, `decided_by`, `decided_at`, `request_generation` and `decision_revision` (uuid, minted per request and per decision, so a decision names the revision the admin had on screen and a stale Approve changes nothing; 0184, 0185). Primary key (user_id, role). Everyone gets `customer` approved on sign-up. Driver mode is a `rider` row with status `requested` until Ali approves [AGREED], or `approved` at once when an access code is redeemed (section 6). A refusal can be asked again after a day; a revoke only through an admin restore. Vendor staff and admin rows are created by admin only.

**addresses**: `id`, `user_id`, `label`, `line`, `phone`, `location` (geography, **optional since 15 Dec 2026** [AGREED: pin drop is the normal path; Ali chose option 3, so a typed address saves with no point and the absent point is the mark the rider's card reads as "no pin, call on arrival", 0175]), `floor`, `apartment`, `landmark`, `note` (all optional, 0156: what a street line cannot hold and a rider needs at the door), `is_default`, `deleted_at`.

**device_tokens**: `id`, `user_id`, `fcm_token` (unique), `platform`, `last_seen_at`.

**user_blocks**: `id`, `user_id`, `reason`, `blocked_by`, `blocked_at`, `lifted_at`. Flag at the configured refusal count [AGREED], block is Ali's decision [AGREED].

## 2. Vendors, types and branches (tasks 0.9, 0.25, 1.6, 1.8, 3.3, 4.7)

**vendor_types**: `code` (pk, for example restaurant, market, supermarket, store), `name` jsonb, `icon_key`, `sort_order`, `is_active`, `item_attributes_schema` jsonb (JSON schema for `items.attributes`, nullable). Seeded with the four types in the spec, and a fifth, `pharmacy`, added by 0341 (26 Dec 2026). New types are inserts.

**vendors**: `id`, `type_code` (fk), `slug` (unique), `name` jsonb, `description` jsonb, `logo_key`, `cover_key` (R2 object keys), `status` (draft, active, suspended), `delivery_mode` (platform_riders or own_riders) [AGREED], `supports_delivery` bool, `supports_pickup` bool, `supports_scheduled` bool, `is_busy` bool (busy mode [AGREED]) plus `busy_until` timestamptz null (0057: when the current pause ends; null with `is_busy` true means paused until the vendor resumes, and every reader goes through `vendor_is_busy()` so an expired pause never shows as busy), `commission_pct_override` numeric null (reserved, inert for money; still copied to the part for audit, see rider-money-model-v1.md), `attributes` jsonb. The vendor-type difference is only data, there are no per-type columns. There is no per-vendor fee mode or fee value: the fee mode, base fee, per-km rate and `vendor_gap_km` are global settings [SPEC PICK, delegated by Ali 51943159]. The pause is per vendor, not per branch: `vendor_set_busy` (0057) writes `is_busy` and `busy_until`, a pause ends by itself, and a paused vendor refuses new orders, pickup included, while still showing as open to customers.

**vendor_branches** [AGREED, Ali 3 Dec]: `id`, `vendor_id`, `name` jsonb, `address` jsonb, `phones` text[] (shown with tap to call and WhatsApp), `location` geography, `prep_time_min` int [AGREED: vendor sets prep time], `is_active`. `name` and `address` are stored in both languages, shaped like `items.name` (`{"ar": "...", "en": "..."}`), so the vendor's Arabic and English text never overwrite each other [Ali 54280626]. Index on `location` (gist).
A vendor writes only the name, the address, the phones and the preparation time of its branch (0051, `update_vendor_branch`); `location` and `is_active` stay with Marketak, and a vendor cannot create a second branch. The first branch is created with the vendor (0055).

**branch_hours**: `branch_id`, `weekday` (0 to 6), `opens` time, `closes` time. Several rows per day allow split shifts. `closes` earlier than `opens` means closing after midnight.

**branch_closures** [MY PICK]: `branch_id`, `starts_at`, `ends_at`, `reason` jsonb (both languages, like `vendor_branches.name`) [Ali 54280626]. Holidays and one-off closures.

**vendor_staff**: `vendor_id`, `user_id`, `staff_role` (owner, staff). A user with a vendor_staff row sees only that vendor.

**vendor_riders** [AGREED]: `vendor_id`, `rider_id`, `linked_by`, `linked_at`. A rider linked to a vendor takes only that vendor's orders, with no money for Ali.

## 3. Catalog, one structure for every vendor type (tasks 0.9, 0.28, 1.9, 3.5, 4.5, 4.6)

**categories**: `id`, `vendor_id`, `name` jsonb, `note` jsonb (section text such as "all crepes include cheese"), `sort_order`, `is_active`.

**items**: `id`, `vendor_id`, `category_id`, `name` jsonb, `description` jsonb, `image_key`, `is_available` bool (sold out toggle), `needs_preparation` bool (set by the vendor per product [AGREED, Ali 51957401]), `sold_by_weight` bool, `price_per_kg` bigint null (only weight items), `attributes` jsonb (brand, pack size, recipe components, and so on), `sort_order`, `deleted_at`. Live rows are only approved content.
The weight columns exist and nothing writes a final weight, so a weight item cannot be sold: the catalog drops it and `place_order` refuses it (0035). `needs_preparation` is the switch that decides whether a part is accepted at placement or waits for the vendor, and it is also what makes a refused item non-returnable.

**item_variants**: `id`, `item_id`, `label` jsonb ("L", "250 g", "12 pieces"), `price` bigint, `weight_g` int null, `pieces` int null, `is_available`, `sort_order`. Every non-weight item has at least one variant (a plain item has one default variant).

**weight_options** [AGREED]: `id`, `item_id`, `grams` int, `sort_order`. The vendor sets them (typically 125, 250, 500, 1000). Estimated line price = `price_per_kg * grams / 1000`, rounded half up.

**option_groups**: `id`, `vendor_id`, `name` jsonb, `kind` (extra or choice), `min_select`, `max_select`. Extras are paid add-ons. Choices are pick-N groups (price 0 by default).
**item_option_groups**: `item_id`, `group_id`, `sort_order`. One group can be shared by many items.
**options**: `id`, `group_id`, `name` jsonb, `price` bigint, `is_available`, `sort_order`.
**option_variant_prices**: `option_id`, `variant_id`, `price`. Overrides the option price for a size.

**item_edits** (approval queue) [AGREED: vendor edits go live only after admin approval]: `id`, `vendor_id`, `item_id` null (null means new item), `proposed` jsonb (full proposed item with variants, options and weight options), `status` (pending, approved, rejected), `submitted_by`, `submitted_at`, `reviewed_by`, `reviewed_at`, `review_note`. A server function applies an approved edit in one transaction. The live item stays unchanged until then. Admin sees before and after.
One pending edit per item (a unique index), so a second proposal for the same item waits for the first to be decided. A live edit carries only the parts the vendor moved: a name, a variant price, the preparation switch, a category move, an archive, or a set of choices, and an archive stands alone (0116, 0169, 0171).
The sold-out toggle (`is_available`) is instant and needs no approval [AGREED, Ali 3 Dec 2026]. The item's picture is the second vendor write that skips this queue and goes live at once (0195), by Ali's decision on 16 Dec 2026: a picture is not a price. Both are named in `AGENTS.md` rule 6 so nobody moves them into the queue.

## 4. Status configuration and events (tasks 0.9, 0.17, 1.13, 5.12)

**status_flows**: `code` (pk: delivery_platform, delivery_own_rider, pickup), `name` jsonb.
**status_steps**: `flow_code`, `code`, `position` int, `set_by_roles` text[] (vendor_staff, rider, admin, system), `text_key` (customer text key, localized in the app), `notifies` bool, `is_terminal` bool, `kind` (normal, cancel, reject). Default delivery steps [MY PICK names]: placed, accepted, preparing, ready, picked_up, on_the_way, delivered, plus cancelled and rejected. Pickup steps: placed, accepted, preparing, ready_for_pickup, collected, plus cancelled and rejected. All of them are seeded; the customer app renders whatever the flow returns, so a new step needs no app rebuild.

**order_events** (append only, trigger blocks update and delete): `id` bigserial, `order_id`, `part_id`, `status_code`, `actor_id`, `actor_role`, `at`, `note`, `meta` jsonb. The push notification is sent from this event [AGREED: push per status change].

Derived order status (a database function, MY PICK): all parts terminal and delivered or collected means delivered; all parts cancelled or rejected means cancelled; otherwise the earliest step among the active parts, shown with each part's own status underneath. Stored in `orders.derived_status` by a trigger on `order_events`.

## 5. Orders (tasks 0.9, 0.16, 0.19, 0.20, 1.11, 1.14, 1.15, 1.26)

**orders**: `id`, `customer_id`, `quote_id` (locks the prices), `address_id` plus snapshot (`address_line`, `address_phone`, `address_location`, `address_floor`, `address_apartment`, `address_landmark`, `address_note`), `payment_method` (check = cash [AGREED]), `scheduled_for` timestamptz null [AGREED: same day only; the column exists and nothing writes it, because scheduled orders are not built], `items_total`, `delivery_fee_total`, `discount_total`, `total_payable` (all bigint), `promo_id` null, `fee_formula` (additive or compounding), `extra_vendor_pct` numeric (snapshot), `out_of_range` bool, `settings_snapshot` jsonb (radius, commission, cancel window, and so on), `derived_status`, `parts_delivered` int (how many bags reached a terminal normal step, which is what lets a customer hear that the first bag of a two-vendor order arrived), `placed_at`, `cancelled_at`, `cancel_reason`, `needs_confirmation_call` bool, `call_confirmed_by`, `call_confirmed_at` [AGREED: flagged customers get a call before dispatch].
Rules: whole-order cancel only, within `cancel_window_min` or until the vendor accepts, whichever comes first [AGREED, scheduled orders have their own rule, OPEN]. [AMENDED 27 Dec 2026: the window is retired. An order is cancellable until a shop accepts it, and `cancellable_until` stays a column that decides nothing (0363).] A server function checks that `scheduled_for` is later the same Cairo day as `placed_at`.

**order_parts** (one per vendor [AGREED]): `id`, `order_id`, `vendor_id`, `branch_id`, `fulfilment` (delivery or pickup) [AGREED, Ali 3 Dec], `delivery_mode` (platform_riders or own_riders, snapshot), `flow_code`, `status_code`, `items_total`, `delivery_fee_step` (audit only: this part's position fee, 0 for pickup; the fee is charged once on the order [SPEC PICK, delegated by Ali 51996583, Q5]), `discount`, `commission_pct` (legacy vendor-rate snapshot, not used for money), `commission_amount`, `vendor_payable`, `prep_time_min` (snapshot), `release_at` (when the part is released to the vendor and dispatch; equals placed time for ASAP orders), `accepted_at`, `ready_at`, `rider_id` null, `cancellable_until`. Checks: a pickup part has no rider and zero delivery fee; a cart mixing a platform-rider part and an own-rider part is rejected by the server [MY PICK, spec non-goal].

**order_items**: `id`, `part_id`, `item_id`, `item_name` jsonb, `variant_label` jsonb, `options` jsonb (snapshot of chosen extras and choices with prices), `note`, `quantity` int, `unit_price`, `line_total`, `is_unavailable` bool, `unavailable_at` timestamptz null, `cancelled_at` timestamptz null [column names MY PICK; AGREED behavior: Ali 51969145, an unavailable item is cancelled after 3 minutes, no customer answer. Both timestamps are written only by a whole-order cancel today, because the per-item flow is not built]. Weight items add: `ordered_grams`, `final_grams` null, `estimated_total`, `final_total` null, `final_set_by`, `final_set_at`, and none of those is written either, for the same reason.
**order_item_price_events** (append only): `order_item_id`, `final_grams`, `final_total`, `actor_id`, `at`. Vendor's final weight and price stand with no approval limit [AGREED]. Order totals and the amount the rider collects are recomputed from final values before delivery. How the price is displayed is OPEN (Q-N).

**refusals**: `id`, `part_id`, `customer_id`, `reason`, `at`. A trigger counts the customer's refusals inside the last `refusal_window_days` (90) and sets `is_flagged` at `refusal_flag_count` (2) [flag count AGREED; rolling window SPEC PICK, delegated by Ali 51980875]; `users.refusal_count` is the count inside the window. A customer who refuses pays the delivery fee [AGREED]. Returnable items: ledger entry `refusal_fee` on the customer account. Non-returnable items: `refusal_fee` plus `refusal_food_due` on the customer account, and a matching `refusal_food_due` on the vendor account, so the vendor is owed the refused food whether or not the customer ever pays it [SPEC PICK, delegated by Ali 51980875]. `vendor_food_due` stays the entry a delivered part writes, which is what keeps "this part was delivered" unambiguous in the ledger. The customer's debt must be zero before a new order; waiving it from the dashboard is decided and not built, so today the debt is only cleared by the customer settling it (see `docs/open-items.md`).

## 6. Riders, shifts and dispatch (tasks 0.22, 0.23, 0.24, 2.3 to 2.12)

**role_codes** [AGREED]: `id`, `code` (unique, ten characters, upper case, letters and digits only, drawn from an alphabet with no 0/O and no 1/I/L so a code read off a screen can be typed), `role` (rider only, never admin), `max_uses` int (1 to 100, one by default), `used_count`, `expires_at` (a week by default), `revoked_at`, `note`, `created_by`, `created_at`. RLS is on with no policy, so a client reads no rows and a secret is not printed on the front of the app; every path in or out is a function (`admin_create_role_code`, `admin_revoke_role_code`, `admin_list_role_codes`, `redeem_role_code`, 0204 and 0206).
**role_code_redemptions**: `code_id`, `user_id`, `redeemed_at`, primary key (code_id, user_id), so one account cannot spend the same code twice.

**riders**: `user_id` (pk), `vendor_id` null (linked vendor, see vendor_riders), `is_online` bool, `current_shift_id`, `created_at`. A rider exists only for an approved `rider` role [AGREED]. `is_online` is only ever true for an approved rider on a live account: a trigger clears it otherwise, so the dispatch board's count cannot count someone who may not ride (0186). Online means an open shift (0188).
**rider_locations**: `rider_id` (pk), `location` geography, `accuracy_m`, `updated_at`. One row per rider, updated in place, latest only [MY PICK]. No history. Not published through realtime. Written only through `rider_report_location` (0176), which writes the caller's own row while `riders.is_online`, and drops a fix that is worse than the accuracy gate or older than three intervals. Because online requires an open shift, a position is only written inside a shift (0188).
**shifts** [AGREED: the ledger needs them]: `id`, `rider_id`, `started_at`, `ended_at`. Shift switch is separate from the online switch (wireframe). One shift is open per rider, held by a unique index. A rider reads his own shifts and writes none (the policy is select-only): `rider_start_shift` opens the period and puts him online in one transaction, `rider_end_shift` closes it and takes him offline, and `rider_shift_summary` answers one shift with the orders it finished and the money the ledger wrote inside it (0188). Ending is refused while a delivery he holds is unfinished, and is not refused for unsettled cash: the period is what the cash is settled against.
**dispatch_offers**: `id`, `part_id`, `rider_id`, `offered_at`, `answer` (accepted, declined), `answered_at`. No offer timer, no steps and no radius: every online rider sees every order, nearest first [AGREED, Ali 51969145, 51973730]. The table only records which rider took or declined a part; whether it is needed at all waits on rules-v1 Q52. Own-rider vendor parts skip the offers and go to linked riders [AGREED]. Pickup parts never get offers.
**alerts** (scheduled jobs, pg_cron): `id`, `kind` (vendor_not_accepted), `part_id`, `due_at`, `fired_at`, `resolved_at`. Vendor alert after 2 minutes from settings [AGREED]. There is no no-rider alert (Ali 51973730, rules-v1 Q50). For scheduled orders the clock starts at `release_at`.

The rider side is reached through these functions, not through the tables:

- becoming a rider: `request_rider_role`, `cancel_rider_request`, `redeem_role_code`; the admin's side is `admin_decide_rider` (approve, reject, revoke, restore, each bound to the revision the admin saw), `money_make_rider` (Add Rider by email, refused on a rejected or revoked row) and the role-code functions;
- presence: `set_rider_online` (a break inside a shift, refused while a delivery is unfinished), `rider_start_shift`, `rider_end_shift`, `rider_shift_summary`, `rider_report_location`;
- the open list and the work: `rider_pool` (every waiting bag an online platform rider may take, nearest first, with the cash he would collect), `rider_claim` (every waiting bag of the order in one statement, refused once another rider has an open bag of it), `rider_orders` (his open bags, one card each), `rider_card_json` (the card, with the order it belongs to, the order's headline step and the cash for the whole order), `rider_order_action` (picked up, on the way, delivered), `rider_drop_order` (hand the order back before pickup), `rider_order_history`;
- money: `rider_statement` and `rider_money_window` (section 7).

## 7. Cash ledger (tasks 0.21, 2.9, 2.10, 3.8, 4.9)

**ledger_entries** (append only): `id`, `account_type` (rider, vendor, customer, platform: the platform account is what the commission entry is written against, 0008), `account_id`, `order_id`, `part_id`, `entry_type` (cash_collected, rider_earning, vendor_food_due, platform_fee, refusal_fee, refusal_food_due, promo_cost, settlement, adjustment), `amount` bigint (signed), `settlement_id` null, `reverses_entry_id` null, `note`, `created_by`, `created_at`. Balance = sum of entries. Corrections are reversing entries. No entry carries a shift: a shift's figures are read from `created_at` between its start and end (0187, 0188).
**settlements**: `id`, `account_type`, `account_id`, `amount` (signed: positive is money in, negative is a payout, 0103), `method` (cash or wallet, 0103), `settled_by`, `settled_at`, `note`. Admin settle-up screen [AGREED]. One balance per account, settled whichever way it points (Ali 65401299, docs/rider-money-model-v1.md).
Written by a server function on delivery and on refusal:
- Platform-rider delivery: rider owes the cash collected (final totals) minus earnings; vendor is owed the food total [AGREED].
- Own-rider vendor parts: no ledger entries at all [AGREED].
- Pickup parts: no ledger entries, because the customer pays the vendor in cash at the branch [AGREED, Ali 3 Dec 2026].
- Rider earning [SPEC PICK, delegated by Ali 51984192]: the delivery fee minus the commission amount (`commission_pct` of the delivery fee, from global settings, snapshotted on the order in `settings_snapshot`; absent snapshot rates fall back to today's global setting). Riders linked to a vendor earn nothing from the platform. The `rider_earning` entry is written on delivery. The rule can change by setting.
- A refusal credits the vendor `refusal_food_due` for the non-returnable food, the same amount the customer owes under that name, so the platform carries it and the vendor loses nothing; `vendor_food_due` stays exclusive to delivery, which is what keeps the delivered-part guard in the refusal writer unambiguous (0024). Returnable food credits the vendor nothing extra, because it goes back.

## 8. Promos (tasks 0.19, 1.12, 3.9, 4.8)

**promos**: `id`, `code` (unique, case insensitive), `source` (platform or vendor) [AGREED], `vendor_id` null (required when source is vendor, and the discount then applies only to that vendor's items), `applies_to` (products, delivery_fee, both) [AGREED], `discount_type` (percent, fixed, free_delivery) [SPEC PICK, delegated by Ali 51992654], `value`, `max_discount` null, `starts_at`, `expires_at`, `reuse_mode` (single_use or reusable_until_expiry, set in the promo config [AGREED, Ali 51989885]), `max_discount` and `total_limit` (both optional, set in the promo config [SPEC PICK, delegated by Ali 51992654]), `total_limit` null, `status` (draft, pending, active, rejected, expired), `approved_by`, `funded_by` (vendor or platform, always equal to `source`: the creator pays [SPEC PICK, delegated by Ali 51992654]). Ali approves vendor promos before they go live [AGREED].
**promo_uses**: `id`, `promo_id`, `user_id`, `order_id`, `amount`, `at`. Unique (promo_id, order_id). Validation and totals are computed on the server.
A vendor creates a code through `vendor_create_promo` (0143) and it is always a draft: products only, never free delivery, always single use per customer, with no maximum discount and no total use limit, because those three are the admin's fields. The vendor's switch submits it (draft to pending) and never writes active; an admin approves or rejects it (0142), and switching a live code off returns it to draft and clears `approved_by` (0141). The pricing side scopes a vendor code's delivery half to a cart that is entirely that vendor's (0144), and a vendor code cannot be one today.

**offer_popups** (0048): `id`, `title` and `body` (jsonb `{ar, en}`, both required), `promo_code` null (display only, the cart still prices it on the server), `starts_at`, `ends_at`, `is_active`. The public reads only a switched-on row inside its dates; an approved admin reads and writes all rows. Text only in v1, no image column.

## 9. Settings and flags (tasks 0.11, 3.10)

**settings**: `key` (pk), `value` jsonb, `description`, `updated_by`, `updated_at`.
**vendor_settings**: `vendor_id`, `key`, `value` (overrides where the spec says per vendor).
**settings_history** (append only): `key`, `old_value`, `new_value`, `changed_by`, `at`.
Seed keys: `multi_vendor_cart_enabled` (true), `max_vendors_per_cart` (3), `extra_vendor_fee_pct` (25), `fee_formula` (additive), `commission_pct` (25, range 20 to 30 [SPEC PICK, delegated by Ali 51984192]), `out_of_range_rule` (per_distance), `distance_factor` (1.3), `unavailable_item_cancel_min` (3), `vendor_alert_min` (2), `refusal_flag_count` (2), `refusal_window_days` (90), `cancel_window_min` (5), `scheduled_dispatch_lead_min` (30), `scheduled_free_cancel_before_min` (60), `scheduled_min_lead_min` (60), `scheduled_vendor_release_min` (60), `delivery_range_km` (no value, Q3 deferred by Ali), `out_of_range_per_km_rate` (defaults to `per_km_rate`), `pickup_hold_min` (60), `pickup_multi_vendor_enabled` (off), `vendor_alert_repeat_min` (2) [all SPEC PICK, delegated by Ali 51996583], `rider_location_interval_s` (30 seconds, Ali 15 Dec 2026, 0176; still a setting, 5 to 300), `rider_max_active_claims` (1, 1 to 10, 0109), `rider_self_signup_enabled` (false: the become-a-rider row and the code field, 0205), `help_whatsapp_number`.

## 10. Notifications and audit (tasks 0.17, 1.20)

**notifications**: `id`, `user_id`, `order_id`, `part_id`, `type`, `status_code`, `text_key`, `params` jsonb, `created_at`, `sent_at`, `read_at`, `delivery_state`. The server sends the status code and text key; the app renders localized text [AGREED rule in AGENTS.md].
**audit_log** (append only): `id`, `actor_id`, `action`, `table_name`, `row_id`, `diff` jsonb, `at`. Written by the admin writes that move money, order status, dispatch, roles or a vendor's state. Settings changes are recorded in `settings_history` instead, and the admin audit page reads both through the `audit_feed` view, which prefixes each table's own id so one page can mix them. Menu approvals and the offers pop-ups write no `audit_log` row, and nothing writes a customer block.

## 11. Indexes (main ones)

- `vendors (type_code, status)`, `vendor_branches` gist on `location`, `branch_hours (branch_id, weekday)`.
- `items (vendor_id, category_id, is_available)`, full text index on item and vendor names (Arabic and English, normalized for Arabic letter variants) [task 1.7].
- `orders (customer_id, placed_at desc)`, `orders (derived_status)`, `orders (scheduled_for)` where not null.
- `order_parts (vendor_id, status_code)`, `(rider_id, status_code)`, `(release_at)` where status is placed.
- `order_events (order_id, at)`, `dispatch_offers (part_id, answer)`, `(rider_id, answer)`.
- `ledger_entries (account_type, account_id, created_at)`, `alerts (due_at)` where `fired_at` is null.
- `promos (code)` unique, `promo_uses (promo_id, user_id)`.

## 12. Row Level Security (tasks 0.10)

RLS is on for every table. Role is taken from `user_roles` through a security-definer helper. Writes that touch money, status, totals or dispatch go only through server functions (no direct client insert or update).
- **Customer:** reads and writes own `users` row, `addresses`, `device_tokens`; reads own orders, parts, items, events, notifications; reads active vendors, branches, hours, catalog, active promos; cannot read other customers or any ledger.
- **Rider:** reads own offers, own active parts and the customer and vendor contact fields only for an accepted part; reads own `rider_locations` row and own shifts and writes neither table directly (the position goes through `rider_report_location`, the shift through the two shift functions); reads own ledger entries. Linked riders see only linked vendors' parts.
- **Vendor staff:** read and write only rows of their own `vendor_id` (branches, hours, items through `item_edits`, options, promos as drafts, own orders and parts); read own vendor balance entries; no access to customer data beyond what the order needs (name, phone, address).
- **Admin:** full read; writes through server functions that log to `audit_log`.
- Append-only tables have no update or delete policy and a trigger that raises an error as a second guard.
- Storage (R2 keys) is served by signed upload through a server function, not direct client write.

## 13. Coverage of the friend's JSON schemas (docs/schema-review-friend-json-v1.md)

- store.schema.json maps to `vendors` plus `vendor_branches` and `branch_hours`; `serviceArea` is not stored yet (the city boundary is deferred, task 1.23) and can be added as `vendor_branches.service_area` or a settings polygon.
- restaurant.schema.json and grocery.schema.json map to `categories`, `items`, `item_variants`, `option_groups`, `options`, `weight_options`. They stay as the bulk import format (task 0.28). The pharmacy file is not used.
- order.schema.json is replaced by `orders`, `order_parts`, `order_items`, `order_events`.

## 14. Open questions that affect this schema

1. Rider earnings are a MY PICK (delivery fee minus commission), Ali can still change them.
2. Q-D is closed (rules-v1 Q7 to Q10, Q54, Q55).
3. Q-M closed (rules-v1 Q28 to Q33, SPEC PICK delegated by Ali 51996583).
4. Q-N closed (rules-v1 Q38 to Q40, SPEC PICK delegated by Ali 51996583).
5. Q-L: pickup step names, cancel rule, pickup in multi-vendor carts.
6. Service area: one city boundary as a polygon in settings, or per branch.
7. Rider location send interval: closed 15 Dec 2026, Ali set 30 seconds (0176).
