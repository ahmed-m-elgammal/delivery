# Marketak (ماركتك) business rules v1

Plain steps with worked examples, so nobody guesses while coding. No code here. Source: `docs/spec-v3.1.md` and `docs/schema-v1.md`. Tags: AGREED = Ali said it. MY PICK = proposal, Ali can change it. OPEN = needs Ali, nothing assumed beyond the stated pick.

All money is whole piasters (100 piasters = 1 EGP) and every division rounds half up, once, at the end of each calculation [MY PICK]. Examples show EGP in brackets. Every number marked "setting" is read from the `settings` table (see section 12) and never hardcoded [AGREED].

## 1. Delivery fee

Inputs per vendor part: fee mode (flat or per distance, set per vendor [AGREED]), `flat_fee`, `per_km_fee`, branch location, customer pin.

1. **Distance.** Straight-line km from the branch to the customer pin, times `distance_factor` (1.3) [AGREED]. Example: 2.0 km straight line gives 2.6 km.
2. **Part fee, flat mode.** The vendor's `flat_fee`. Example: 2500 [25.00].
3. **Part fee, per-distance mode.** `per_km_fee` times the distance in km, half up [MY PICK: no base fee and no minimum, a minimum fee is OPEN]. Example: 500 per km [5.00] x 2.6 km = 1300 [13.00].
4. **Out of range** [AGREED: never blocked, the customer is told it costs more]. If the distance is more than `delivery_range_km`, the part fee is multiplied by `out_of_range_multiplier` (2) when `out_of_range_rule` is "double" [MY PICK default]. If the rule is "per_distance", the part is priced as in step 3 instead. The customer sees the higher fee before ordering [AGREED]. OPEN: the value of `delivery_range_km` (this is not the 3 km dispatch radius; it is how far a vendor delivers at the normal fee).
5. **Single vendor.** The order fee is the part fee.
6. **Several vendors** (needs `multi_vendor_cart_enabled`, at most `max_vendors_per_cart`, 3 or 5 [AGREED]). Base = the highest part fee in the cart [MY PICK]. n = number of vendors. Extra percent = `extra_vendor_fee_pct` (25) [AGREED]:
   - Additive (default [MY PICK]): fee = base + (n - 1) x base x pct.
   - Compounding: fee = base x (1 + pct) to the power (n - 1), rounded half up.
   - Example, base 2500, 3 vendors, 25%: additive 2500 + 2 x 625 = 3750 [37.50]; compounding 2500 x 1.5625 = 3906.25, rounds to 3906 [39.06]. Both match the spec.
7. **Mixed example with out of range.** Vendor A flat 2500, in range. Vendor B flat 2000, out of range, doubled to 4000. Base = 4000. Two vendors, additive 25%: 4000 + 1000 = 5000 [50.00].
8. **Splitting the fee over parts** (needed for ledger and commission) [MY PICK]: in proportion to each part fee, rounding half up, remainder to the first part. Example: parts 2500 and 4000, total 5000: A = 5000 x 2500 / 6500 = 1923, B = 3077.
9. **Mixed delivery** is blocked: a cart cannot mix a platform-rider vendor and an own-rider vendor [MY PICK, spec non-goal]. Own-rider vendor parts use that vendor's own fee settings [AGREED].
10. The fee, the formula used and the out-of-range flag are stored on the order, with a snapshot of the settings [AGREED].

## 2. Promos and order total

1. **Types.** Platform promo (from Ali): on the delivery fee, or on products too. Vendor promo: only that vendor's own products, and it may also promote delivery [AGREED]. Both kinds need Ali's approval before they go live [AGREED].
2. **Shape.** Percent or fixed amount, with `max_discount`, expiry, per-customer limit [DEFAULT, unconfirmed, Q-D].
3. **How many.** One promo code per order [MY PICK]. OPEN: whether a vendor promo and a platform promo may combine.
4. **Order of calculation.**
   - Items total = sum of line totals (final prices for weight items).
   - Product discount: percent x the eligible items, capped by `max_discount`, never more than the eligible items. A fixed amount is capped the same way.
   - Delivery discount: percent or fixed on the delivery fee, never below zero.
   - Total payable = items total - product discount + delivery fee - delivery discount.
5. **Example.** Items 20000 [200.00], vendor promo 10% capped at 3000: discount 2000. Fee 2500 (flat). Total = 20000 - 2000 + 2500 = 20500 [205.00]. Separate example: same order with a platform promo of 1000 off the delivery fee instead: total = 20000 + 2500 - 1000 = 21500 [215.00].
6. **Who pays** [DEFAULT, unconfirmed, Q-D]: a vendor promo is paid by the vendor (taken off the vendor payable). A platform delivery promo is paid by Ali (taken off his commission).
7. **Per-customer limit and expiry** are checked on the server when the order is placed, and the use is saved in `promo_uses`.

## 3. Commission and rider earnings

1. **Commission** = `commission_pct` x the delivery fee (gross, before any promo), half up. One global value for now, about 20 to 30, exact number not fixed [AGREED]. A per-vendor override exists in the schema but is not used yet.
2. **Rider earning** [MY PICK, Ali said "see what fits"] = delivery fee - commission. Vendor-linked riders earn nothing from the platform [MY PICK].
3. **Example.** Fee 3750, commission 25%: commission = 937.5, rounds to 938 [9.38]; rider earns 3750 - 938 = 2812 [28.12].
4. **Platform delivery promo:** the customer pays less, the rider still earns the same, and Ali's net on that fee is commission minus the promo (can be negative) [MY PICK].
5. **Own-rider vendors:** pay Ali nothing, no commission, no ledger entries [AGREED].

## 4. Placing an order (checks on the server)

1. Signed in, profile complete, not blocked [AGREED]. Guests cannot order [AGREED].
2. Every item available, vendor open and not busy at the time (scheduled orders: open at the chosen time), vendor supports the chosen fulfilment.
3. Prices and fees recomputed on the server from the quote; the app total is never trusted.
4. Payment method is cash only [AGREED].
5. A customer flagged for refusals gets `needs_confirmation_call` set (section 7).
6. The order and its parts are created with status `placed`. Each part has its own status [AGREED, MY PICK design].

## 5. Dispatch and rider offers

Applies to platform-rider delivery parts only. Pickup parts and own-rider vendor parts never use this flow.

1. **Start.** Dispatch starts when all active parts of the order have been accepted by their vendors [MY PICK, so riders are not tied up if a vendor rejects]. OPEN: whether to start earlier using the prep time. Scheduled orders start at `release_at` (section 8).
2. **Eligible riders.** Online, shift started, no active order [MY PICK, "free" in the spec], last location fresh. OPEN: can a rider take a second order before finishing the first? One rider carries all parts of a multi-vendor order [AGREED].
3. **Rank.** Straight-line distance from each rider's last location to the first pickup branch, nearest first. Only riders within `dispatch_radius_km` (3) [MY PICK]. Ties: the rider idle longest [MY PICK].
4. **Offer.** Offer to the nearest rider with a time limit `offer_seconds` (30) [MY PICK]. If declined or timed out, offer to the next, up to `offer_rider_count` (3) [MY PICK].
5. **Open list.** After the third offer fails, or if fewer than one rider is in the radius, the order goes to the open list for all online riders on shift [MY PICK]. The first rider to accept wins; the accept is atomic so two riders cannot take the same order.
6. **After accepting** the rider sees customer and vendor details and can call or WhatsApp both [AGREED]. Each offer is saved in `dispatch_offers` with its answer.
7. **No rider.** If no rider has accepted `no_rider_alert_min` (5) minutes after dispatch starts, Ali gets an alert and assigns a rider manually in the admin dashboard [AGREED]. A manual assignment skips the timer.
8. **Example.** Riders at 0.8 km, 1.9 km, 2.7 km, 3.4 km from the branch. Radius 3 km: the first three are in range. Offer 1 goes to the 0.8 km rider (30 s). Declines, so offer 2 goes to 1.9 km. Times out, so offer 3 goes to 2.7 km. Times out, so the order goes to the open list, where the 3.4 km rider can also take it.
9. **Own-rider vendor parts** [AGREED: skip the rider list]. They go only to riders linked to that vendor, shown on their own list; first to accept wins, or the vendor marks the part directly. OPEN: does the vendor choose the rider, or can any linked rider take it (MY PICK: any linked rider)? The vendor or the linked rider sets on the way and delivered. No money for Ali.

## 6. Cancel and item-unavailable

1. **Customer cancel** [AGREED]: whole order only, no partial cancel. Allowed for `cancel_window_min` (5) minutes after placing, or until the vendor accepts, whichever comes first. Markets and supermarkets use the same rule [AGREED].
2. **Several vendors** [MY PICK]: cancel is allowed only while every part is still `placed` and the window is open.
3. **After that** the customer uses the Help button to reach Ali on WhatsApp with the order number filled in [AGREED]. Ali handles refunds. No money moves in the app.
4. **Vendor rejects** a part: the customer is notified. If it is the only part, the order is cancelled. In a multi-vendor order the customer confirms or cancels (same flow as item unavailable) [MY PICK].
5. **Item runs out after the order** [AGREED]: the vendor marks it unavailable (instant [AGREED]). The customer confirms or cancels that item. Totals are recomputed (promo recalculated on the new items). If every item in a part is cancelled the part is cancelled. OPEN: how long the customer has to answer and what happens if they do not.
6. Every status change writes a row in `order_events` and sends a push [AGREED].

## 7. Refusals, flags and the confirmation call

1. **Refusal.** A customer who does not take the order at the door is a refusal. The rider records it with a reason; the part ends as refused [AGREED]. The customer owes the delivery fee [AGREED]. OPEN: how it is collected (the rider cannot collect on a refused order), whether the customer account carries a debt, and who bears the cost of the food (vendor, Ali or the customer). The ledger needs an account type for customers if the fee is recorded.
2. **Flag.** After `refusal_flag_count` (2) refusals the customer is flagged [AGREED]. OPEN: do refusals count for life or inside a time window?
3. **Block.** Ali sees the flag and decides whether to block [AGREED]. A blocked customer cannot place orders.
4. **Confirmation call.** A flagged customer's orders are held before dispatch until Ali calls and records the confirmation in the admin dashboard [AGREED]. MY PICK: the vendor still sees and can accept the order; only dispatch waits, and the vendor sees a "waiting for confirmation" note.
5. **Example.** Customer refuses order 1 (count 1) and order 2 (count 2, flagged). Order 3 is placed: held, Ali calls and confirms, dispatch starts.

## 8. Scheduled orders (same day only, AGREED)

1. At checkout the customer chooses ASAP or any time later the same day [AGREED]. Same day means the same date in Africa/Cairo. Slots after midnight are not offered (OPEN: vendors that close after midnight).
2. Earliest slot = now + the lead time [MY PICK]. Slot size: the window is the whole day (any time), so no fixed slot grid [AGREED].
3. **Vendor closed at the chosen time:** the app tells the customer. OPEN: block that time, or offer the next open time (default if Ali does not answer: block the closed times so they cannot be picked).
4. The server stores `scheduled_for` and sets `release_at` = `scheduled_for` - lead, where lead = the larger of `scheduled_dispatch_lead_min` (30) and the branch prep time [MY PICK].
5. Until `release_at` the order is visible to the customer and to the vendor in a Scheduled tab, but not on the live board, and no vendor alert or dispatch runs. At `release_at` a scheduled job releases it: the vendor gets the new-order alert (2 minute clock starts) and dispatch starts after acceptance as in section 5 [MY PICK: "vendor accepts as usual"].
6. **Cancel:** free until `scheduled_free_cancel_before_min` (60) before the slot [MY PICK]. OPEN: the rule after that.
7. **Example.** Placed 10:05, chosen time 15:00, prep time 25, lead = max(30, 25) = 30. Release at 14:30. Vendor alert clock starts 14:30. Free cancel until 14:00.

## 9. Pickup (AGREED, Ali 3 Dec)

1. The customer chooses pickup at checkout if the vendor supports it. They come to the branch themselves.
2. No rider, no dispatch, no delivery fee, no commission [AGREED].
3. Status steps from the pickup flow in config [MY PICK names]: placed, accepted, preparing, ready for pickup, collected. A push is sent at "ready for pickup".
4. The customer pays the vendor in cash at the branch, so no ledger entries are written [AGREED].
5. The customer sees the branch address, phone and a map link. Prep time is shown.
6. Cancel uses the same 5 minute or until-accepted rule [MY PICK]. OPEN: a customer who never collects (vendor marks it cancelled; does it count as a refusal?), and pickup inside a multi-vendor cart (Q-L).

## 10. Weight items (AGREED, Ali 3 Dec)

1. The vendor sets the item's `price_per_kg` and the weight options the customer can choose, typically 125 g, 250 g, 500 g, 1 kg.
2. **Estimate** = `price_per_kg` x grams / 1000, half up. The app shows it as an estimate with the note "final price confirmed by the shop".
3. The shop weighs and records the final grams. **Final price** = `price_per_kg` x final grams / 1000, half up. The vendor's final weight and price stand with no approval limit [AGREED].
4. Allowed until the part is picked up [MY PICK]. Every change is saved with who and when in `order_item_price_events`.
5. Order totals are recomputed: items total (final values), percent promo recalculated on the final items, delivery fee unchanged. The customer is notified before delivery [AGREED]; how it is displayed is OPEN (Q-N). The rider sees the updated amount to collect.
6. **Example.** Rice at 4500 per kg [45.00]. The customer orders 3000 g: estimate 13500 [135.00]. The shop weighs 3200 g: final 14400 [144.00], 900 [9.00] more. With fee 2500 the total goes from 16000 [160.00] to 16900 [169.00].
7. A customer who refuses at the door follows the refusal rule (section 7) [AGREED].

## 11. Cash ledger and settlement

Entries are append-only; a mistake is fixed by a reversing entry [MY PICK].

1. **Platform-rider delivery, delivered.** The rider collects the total payable in cash. Entries: rider `cash_collected` +total; rider `rider_earning` -(fee - commission); vendor `vendor_food_due` +(items total - vendor-paid promo); `platform_fee` for Ali's commission.
2. **Rider balance** = cash collected - earnings (the rider owes Ali this) [AGREED]. **Vendor balance** = the food total Ali owes the vendor [AGREED].
3. **Example.** Items 20000, vendor promo 2000, fee 2500, total collected 20500. Commission 25% = 625, rider earning 1875. Rider owes 20500 - 1875 = 18625. Vendor is owed 18000. Ali keeps 18625 - 18000 = 625, equal to the commission.
4. **Settle up** [AGREED]: in the admin screen Ali records a settlement for a rider (cash handed over) or a vendor (cash paid). A `settlements` row and a `settlement` entry bring the balance down. Reports show orders per day, delivery fees, rider cash owed and vendor totals [AGREED].
5. **No entries** for own-rider vendor parts and for pickup parts [AGREED].
6. **Refused order:** a `refusal_fee` entry as described in section 7 (OPEN).
7. A rider with unsettled cash cannot delete their account [MY PICK, proposed to Ali, answer pending].

## 12. Alerts

1. **Vendor not accepting.** If a part is not accepted `vendor_alert_min` (2) minutes after release, Ali gets an alert to call the vendor [AGREED]. The alert stays visible and sounding on the admin board until the part is accepted or Ali resolves it [MY PICK]. The vendor dashboard also keeps ringing.
2. **No rider.** See section 5, step 7 (5 minutes) [AGREED].
3. Both alerts are scheduled jobs on the server with `due_at`, not timers in a phone [AGREED]. The alert and the push go out even if no one has the dashboard open.

## 13. Vendor edits and approvals

1. A vendor can edit menu items and prices, but the edits go to the approval queue and the live menu stays unchanged [AGREED].
2. Ali sees before and after, and approves or rejects with a note. Approving applies the change in one step. Pending state is shown to the vendor.
3. Opening hours, preparation time and busy mode are changed by the vendor and apply at once [AGREED: vendor sets these].
4. Sold-out and available again are instant [AGREED].
5. Vendor promos go through the same approval before going live [AGREED].
6. Every approval is written to the audit log.

## 14. Settings each rule reads

| Rule | Settings keys |
| --- | --- |
| Fee | `distance_factor` (1.3), `fee_formula` (additive or compounding), `extra_vendor_fee_pct` (25), `multi_vendor_cart_enabled`, `max_vendors_per_cart` (3 or 5), `out_of_range_rule`, `out_of_range_multiplier` (2), `delivery_range_km` (OPEN value); per vendor: `fee_mode`, `flat_fee`, `per_km_fee` |
| Commission and earnings | `commission_pct` (about 20 to 30, one global value) |
| Dispatch | `dispatch_radius_km` (3), `offer_seconds` (30), `offer_rider_count` (3), `no_rider_alert_min` (5) |
| Alerts | `vendor_alert_min` (2), `no_rider_alert_min` (5) |
| Cancel and refusal | `cancel_window_min` (5), `refusal_flag_count` (2) |
| Scheduled | `scheduled_dispatch_lead_min` (30), `scheduled_free_cancel_before_min` (60) |
| Help | `help_whatsapp_number` |
| Rider location | `rider_location_interval_s` (OPEN) |

New keys compared with the schema doc seed list: `out_of_range_multiplier`, `delivery_range_km`.

## 15. Open questions (summary, for Ali)

1. What is the normal delivery range (`delivery_range_km`) beyond which the fee is doubled?
2. Per-distance fee: any base fee or minimum fee?
3. Can a vendor promo and a platform promo be used together? (and Q-D: who pays)
4. Dispatch: start when vendors accept, or earlier? Can a rider take a second order while carrying one?
5. Own-rider vendors: does the vendor pick the rider, or can any linked rider take the order?
6. Refusals: how the delivery fee is collected, who bears the food cost, do refusals expire?
7. Item unavailable: how long does the customer have to answer?
8. Scheduled: closed-vendor behavior (block or offer another time), the cancel rule after the free window, vendors that close after midnight.
9. Pickup: step names, no-show handling, pickup in multi-vendor carts.
10. Weight items: how the final price is displayed to the customer and rider.
11. Rider earnings: confirm the MY PICK (delivery fee minus commission).
