# Review of the five JSON schema files (order, store, restaurant, grocery, pharmacy)

Reviewed against: spec v3.1, AGENTS.md, and the data model plan (one part per vendor, status config table, append-only events, ledger, integer piasters, settings table, RLS on Postgres). I read the files by eye. I did not run them through a JSON Schema validator.

## What these files are

They describe the shape of storefront and order documents (what the app and API send and receive). They are not a database design: no tables, keys, constraints, or security rules. That is fine, but it means they cover the catalog and the order document well and the rest of the system not at all.

## Short verdict

Good base for the catalog and the order document. Adapt, do not adopt as is. Three real conflicts with the spec (status list, pharmacy, cancel rule) and several things the spec needs that are missing (ledger, dispatch, fee details, promos, customer id, branch on the order).

| File | Verdict | Why |
| --- | --- | --- |
| store.schema.json | Adapt | Good bones. Remove rating and minOrder, add delivery mode and fee settings, prep time, remove pharmacy type. |
| restaurant.schema.json | Adopt, small changes | Best file. Built from 16 real local menus. Variants, extras, choices fit how menus here work. |
| grocery.schema.json | Adapt | Fine for markets and supermarkets. Needs an availability flag and a decision on weight pricing. |
| pharmacy.schema.json | Do not use | Contradicts the no-medicine rule. |
| order.schema.json | Adapt heavily | Right idea (sub-order per store, price snapshot). Status enum, cancel rule and totals conflict with the spec. |

## What is good

- Money is an integer in minor units (piasters). Matches our rule.
- Order has a sub-order per store with its own status. Matches "one part per vendor".
- Order lines are snapshots of name, variant, extras and price, so later menu edits never change old orders. Same as our plan.
- quoteId locks prices at order time. Useful for the fee engine.
- Restaurant items cover what real menus need: sizes and pieces as variants, paid extras, extras priced by size, pick-N choice groups, notes per category, sold by kilo.
- Branches with their own phone numbers and opening hours, including split shifts and closing after midnight. Covers the vendor phone numbers Ali wanted on the vendor page.
- serviceArea (radius or polygon) is a good fit for the deferred city boundary and the in-range test.
- Arabic and English names on everything.
- Menu shape is a good bulk import format for the photo-to-data menu work in the spec.

## Conflicts with the spec

1. Status list is a hardcoded enum: pending, accepted, preparing, ready, pickedUp, delivered, cancelled, rejected. Spec has seven steps (Placed, Accepted, Preparing, Ready, Picked up, On the way, Delivered) and our rule is status as a config table. "On the way" is missing and "pending" does not match "Placed". No event log, no actor, no time per change, no derived order status.
2. Pharmacy. Spec: no medicine, no prescription items. The file has a pharmacy store type, scientific name, form and strength, and prescriptionRequired. Note that Ali's first message listed pharmacies, and spec v3.1 later excluded medicine. Ali should confirm that the exclusion stands. If it stands, drop the file and the pharmacy type; a store selling skincare is a normal store using the grocery shape.
3. Cancel rule. File: cancellableUntil is computed after acceptance, per store. Spec: whole order only, 5 minutes or until the vendor accepts, one global setting. The order totals "recomputed after any cancellation" and cancel per sub-order also allow partial cancel, which is a v1 non-goal.
4. Store.rating. Spec: no ratings in v1. Remove.
5. Store.minOrder. Spec: no minimum order. Remove, or keep fixed at 0.
6. Store.deliveryFee is one amount. Spec: flat or per-distance per vendor, plus multi-vendor extra and out-of-range rule. Needs mode and parameters.
7. Payment status pending/paid/failed/refunded and "cancelling means no charge". Spec: a refused order still pays the delivery fee, and cash goes through the ledger (collected, earned, owed, settled). No ledger in the files.
8. Fulfilment has pickup and scheduled slots. Neither is in the spec. Treat as out of scope for v1 unless Ali adds them.
9. Money rounding is not stated. We set integer piasters, round half up.

## What is missing

- Order has no customerId.
- Sub-order has no branchId (which branch to pick up from), no prep time, no accepted time.
- Sub-order has no delivery mode (platform riders or own riders) or linked rider.
- Totals have no fee breakdown: per-vendor fee, extra vendor percent, formula used (additive or compounding), out-of-range flag, commission, promo reference, who pays the promo. Spec says the order stores the fee and formula used.
- Address: geo is optional. Spec requires a dropped pin before ordering.
- No availability flag on grocery products. Spec says the vendor marks any item unavailable after the order and the customer confirms or cancels that part. Lines need a state for that answer.
- No approval flow for vendor menu and price edits (pending edits). menuVersion alone does not cover it.
- Not covered at all: users and roles, riders, shifts, dispatch offers, cash ledger, promos, settings and feature flags, refusal counts and blocks, notifications.
- Weight-priced products: priceEstimated and a weight the store finalises later means the total changes after the order. The spec never says how that works with fixed totals, cash collection and the ledger. Needs a decision before it is built.

## Smaller points

- Four catalog shapes (restaurant menu, grocery catalog, pharmacy catalog, each with categories) differ only in a few fields. In the database use one items table (with optional variants, extras, choices and unit) and keep the separate shapes only as import and API formats.
- Two fixed language fields (name, nameEn) are fine for Arabic and English, but a translations column would make a third language cheaper. Optional.
- IDs are strings. In Postgres use uuid.
- Branches add complexity. The spec has one profile per vendor. The friend's menus show a vendor with two branches, so keep branches if Ali has such vendors, otherwise start with one.
- Images are URL or path. Use the R2 object key, resized on upload.

## Recommended way to use them

1. Keep restaurant and grocery (with the fixes above) as the catalog import and API format. Use them for the bulk menu loading.
2. Keep store as the vendor profile shape after the removals and additions above.
3. Rewrite order to our model: order, order_parts (status derived from the config table), order_events, order_items, fee breakdown, customer, branch, delivery mode, promo. Keep the snapshot and quoteId ideas.
4. Drop pharmacy.
5. Our schema doc (users, roles, riders, dispatch, ledger, promos, settings, RLS) stays the plan for everything the files do not cover.

## Questions for Ali

1. Pharmacies: is the no-medicine rule final, so the pharmacy file is dropped?
2. Do any vendors have more than one branch at launch?
3. Items sold by weight (spices, fruit, meat): is the price fixed at order time, or does the store confirm the final weight and price? If the final price can change, the customer must see that before ordering.
4. Are pickup orders and scheduled orders wanted? The spec has neither.
