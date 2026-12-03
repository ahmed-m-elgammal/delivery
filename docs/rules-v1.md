# Marketak (ماركتك) business rules v1

Plain numbered steps with worked examples. No code. Source: `docs/spec-v3.1.md` and `docs/schema-v1.md`. Ali asked for no assumptions (3 Dec 2026), so this file only states what he agreed or what he delegated to us in the spec. Everything else is an open question with no default.

Tags:
- AGREED: Ali said or confirmed it.
- SPEC PICK: Ali delegated the choice ("choose the best") and it is in spec v3.1 as MY PICK. Ali can still change it.
- PROPOSED: told to Ali in chat, not confirmed by him. Shown only so the question is concrete. Not a rule until he says yes.
- OPEN: needs Ali. Nothing is assumed and no default is applied.

Numbers in examples are illustrations. Every number in a rule is a setting (section 12), never hardcoded [AGREED]. Money is whole piasters (100 = 1 EGP) [stated in the schema plan]. Delivery fee rounding: down by default, up is a dashboard option [AGREED, 51919608]. Rounding of other money is nearest, half up [AGREED, 51938736], so examples avoid cases that need it, except the two the spec itself gives.

## 0. Open questions, grouped by rule

**Rounding (all money)**
- Q1. CLOSED: delivery fee rounds down by default, up as a dashboard option [AGREED, 51919608]. All other money (commission, rider earnings, promos, weight items) rounds to the nearest, half up [AGREED, Ali chose option A, 51938736].

**Delivery fee (section 1)**
- Q2. CLOSED: per-km mode is base plus a per-km rate; the minimum fee is the flat base; the base is one global dashboard value, no per-vendor override [AGREED, 51919608, 51933548, 51938736].
- Q46. CLOSED [SPEC PICK, delegated by Ali 51943159]: the fee mode is one global setting, no per-vendor fee mode, flat fee or per-km value.
- Q3. DEFERRED by Ali (51933548): the out-of-range distance will be decided after he studies the map. Not assumed, not blocking; it is a setting with no value yet.
- Q4. MOOT: the base is one global value (Q2) and the mode is global (Q46), so every vendor in a cart has the same base for the +25% step.
- Q5. How is the cart's delivery fee split between the vendor parts, if it must be (for the commission and the ledger)?
- Q6. In a multi-vendor cart where one vendor is out of range, does the out-of-range rule apply to that vendor's part only or to the whole fee?
- Q44. Out of range: Ali said the fee is added by distance. Does per-distance replace the earlier default of doubling the fee, and what exact amount per km beyond the range (Q3 still open: from what distance)?
- Q45. Multi-vendor with per-distance fees. Settled: distance is vendor to vendor from the previous vendor; the step is 25% of the base per added vendor; beyond 1 km the charge is the per-km rate on the gap plus the 25% step [AGREED]. The 1 km is a dashboard setting `vendor_gap_km` [SPEC PICK, delegated by Ali 51943159]. Still open: is the first vendor's distance measured to the customer?

**Promos (section 2)**
- Q7. CLOSED [SPEC PICK, delegated by Ali 51992654]: promo types are percent off, fixed amount off and free delivery; a promo runs for its period (start and end); each promo has an optional maximum discount and an optional total use limit, set in the promo config (Q54).
- Q8. CLOSED [SPEC PICK, delegated by Ali 51992654]: the creator pays: a vendor promo is paid by the vendor, a platform promo by Ali.
- Q9. CLOSED [AGREED, Ali 51989885, "as you said 3"]: one promo code per order. Ali added (51989885): a customer can use the same code on later orders until the promo period ends; this is an option he sets in the promo config, either single use per customer or reusable until it expires.
- Q10. CLOSED [SPEC PICK, delegated by Ali 51992654]: the vendor discount is applied first, then the promo code on the new total.
- Q54. CLOSED [SPEC PICK, delegated by Ali 51992654]: each promo has an optional maximum discount and an optional total use limit, set in the promo config.
- Q55. CLOSED [SPEC PICK, delegated by Ali 51992654]: a discount never takes a total below zero.

**Commission and rider earnings (section 3)**
- Q11. CLOSED [SPEC PICK, delegated by Ali 51984192]: the rider earns the delivery fee minus the commission.
- Q12. CLOSED [SPEC PICK, delegated by Ali 51984192]: the default commission is 25%, a dashboard setting, range 20 to 30.
- Q13. CLOSED [SPEC PICK, delegated by Ali 51984192]: when a platform promo covers the delivery fee, the commission is taken from the original (full) fee.

**Dispatch (section 5)**
- Q14. Settled [AGREED, Ali 51950067 and 51953592]: for orders that need preparation, dispatch starts when the vendor accepts; for orders that need no preparation, the rider can be sent straight away, at order placement.
- Q48. CLOSED: each product has a "needs preparation" switch that the vendor sets [AGREED, Ali chose option B, 51957401].
- Q49. CLOSED [AGREED, Ali 51973730]: for a vendor part with a made-to-order item and a ready item, dispatch starts when the vendor accepts (the made-to-order item decides). Still open: when a multi-vendor order has one vendor part that needs no preparation and another that does, does a no-preparation part count as "first" so the rider goes at placement? No default.
- Q15. MOOT: every online rider sees every order (Q51), so "free rider" no longer decides who gets an offer.
- Q16. MOOT: the list is sorted nearest first, no one is offered an order first (Q51).
- Q17. SUPERSEDED by Q51: there is no radius step, every online rider sees every order.
- Q18. Own-rider vendors: does the vendor choose which of its linked riders gets the order, or can any linked rider take it (first to accept)?
- Q19. CLOSED [AGREED, Ali 51970964]: in a multi-vendor order with platform delivery, a rider is sent when the first vendor accepts; the rider collects from that vendor, then goes on to the next, no pressure.

**Cancel and unavailable items (section 6)**
- Q20. CLOSED [SPEC PICK, delegated by Ali 51957401]: in a multi-vendor order the customer can cancel while at least one vendor has not accepted.
- Q21. CLOSED: if a vendor rejects its part of a multi-vendor order, the customer chooses to continue with the others or cancel everything [AGREED, Ali 51950067].
- Q47. SUPERSEDED [AGREED, Ali 51969145]: riders have no countdown and no offer timer. The `offer_seconds` setting is removed. The no-rider alert time is OPEN (Q50).
- Q22. CLOSED [AGREED, Ali 51969145]: when a vendor marks an item unavailable, the customer is told and that item is cancelled after 3 minutes; the rest of the order continues, also in multi-vendor orders; the customer makes no decision. The 3 minutes is a dashboard setting `unavailable_item_cancel_min`.
- Q50. CLOSED [AGREED, Ali 51973730]: no alert to Ali when no rider takes an order; he watches the live board. Manual rider assignment from the admin dashboard stays available.
- Q51. CLOSED [AGREED, Ali 51973730]: every online rider sees every order in the list, sorted nearest first. This replaces the nearest-rider chain and the 3 km radius.
- Q52. Once one rider takes an order, does it leave the list for the other riders (only one rider per part)? Not stated, no default.

**Refusals (section 7)**
- Q23. CLOSED [SPEC PICK, delegated by Ali 51980875]: the customer's debt sits on their account in the ledger and must be settled before their next order; admin can waive it from the dashboard.
- Q24. CLOSED. Ali's guidance (51980875, as relayed): if the item can be returned the customer pays the delivery fee; if it is like food it cannot be returned and the restaurant is not refunded again. Picks [SPEC PICK, delegated by Ali 51980875]: a returnable item goes back to the vendor, the vendor loses nothing, the customer owes the delivery fee. A non-returnable item: the customer owes the food plus the delivery fee, and the platform pays the vendor in full so the vendor is not hurt. A mixed cart: each item follows its own rule.
- Q53. CLOSED [AGREED, Ali 51984192, "yes as you decided"]: returnable means needs preparation is off, non-returnable means it is on; one switch, no separate returnable switch.
- Q25. CLOSED [SPEC PICK, delegated by Ali 51980875]: the rider earns as normal on a refused order. The amount follows Q11.
- Q26. CLOSED [SPEC PICK, delegated by Ali 51980875]: refusals count inside a rolling 90 days (`refusal_window_days`); flag at 2 refusals (`refusal_flag_count`, flag count AGREED earlier). Both are dashboard settings.
- Q27. CLOSED [SPEC PICK, delegated by Ali 51980875]: a flagged customer's order waits for admin approval before the vendor starts preparing, so the vendor never cooks at risk. The vendor does not see it until Ali approves.

**Scheduled orders (section 8)**
- Q28. Confirm the proposal: riders are dispatched about 30 minutes before the chosen time.
- Q29. Confirm the proposal: free cancel until 1 hour before the chosen time. What is the rule after that?
- Q30. What is the earliest time a customer can choose (for example at least 30 minutes from now)?
- Q31. A vendor closed at the chosen time: block that time, or offer the next open time?
- Q32. Vendors that close after midnight: can a customer schedule for after midnight (next calendar day)? Same day only is agreed.
- Q33. When does the vendor see a scheduled order (right away, or only when it is released), and when does its 2 minute alert clock start?

**Pickup (section 9)**
- Q34. Pickup step names (proposed: placed, accepted, preparing, ready for pickup, collected).
- Q35. Pickup cancel rule: same 5 minutes or until accepted?
- Q36. A customer who never comes to collect: what happens and does it count as a refusal?
- Q37. Can pickup be used in a multi-vendor cart?

**Weight items (section 10)**
- Q38. Until which step can the shop change the final weight and price (for example only before the rider picks it up)?
- Q39. How is the final price shown to the customer (push, screen) and to the rider?
- Q40. A percent promo on a weight item: calculated on the final price or the estimate?

**Cash ledger (section 11)**
- Q41. A rider with unsettled cash who asks to delete the account: block the deletion until settled? (Asked, no answer yet.)

**Alerts (section 12)**
- Q42. When the 2 minute vendor alert fires and nobody acts, does it repeat or stay until resolved?

## 1. Delivery fee

1. Distance = straight-line km between the vendor branch and the customer pin, times `distance_factor` (1.3) [AGREED]. Example: 2.0 km straight line gives 2.6 km.
2. The fee mode (flat or per-distance) is one global dashboard setting, flat by default [SPEC PICK, delegated by Ali 51943159]. This replaces the earlier "set per vendor" rule, which Ali had agreed before he chose one global base fee.
3. Flat mode is an option and the default one [AGREED, Ali 3 Dec, 51898443]: the part fee is the global base fee. Example: 2500 [25.00].
4. Per-distance mode is an option, priced by km, for example 5 per km [AGREED as stated by Ali, 51898443]. Formula: base plus a per-km rate; the per-km rate is a dashboard setting, not hardcoded [AGREED, Ali 51919608]. The minimum fee is the flat base [AGREED, 51933548]. The base is one global dashboard value, no per-vendor override [AGREED, 51938736]; how this fits the per-vendor fee mode is OPEN (Q46).
5. Out of range: no order is ever blocked, the customer is told it costs more and sees the higher fee before ordering [AGREED]. Ali said an out-of-range order adds a fee by distance [AGREED as stated, 51898443]. The earlier default "double the fee" [SPEC PICK, setting `out_of_range_rule`, switchable to per-distance] is now OPEN: does per-distance replace doubling as the default (Q44)? The distance at which a vendor counts as out of range is DEFERRED by Ali until he studies the map (Q3).
6. Several vendors in one cart: only when `multi_vendor_cart_enabled` is on, at most `max_vendors_per_cart` (3 or 5) [AGREED]. Each added vendor raises the delivery fee by `extra_vendor_fee_pct` (25) [AGREED].
   - Ali's flat example [AGREED as stated, 51898443]: v1 is 25, v2 is 25 x 1.25, v3 is 25 x 1.50, and so on (each added vendor adds 25% of the base, additive). Asked whether the customer pays the sum or only the last figure, Ali said "the last one" [stated, 51902975]. The customer pays only the last figure as the total, not the sum (37.50 for 3 vendors) [AGREED, Ali 51907769]. The backend calculates the fee before the order is placed [AGREED, 51902975].
   - Multi-vendor with per-distance fees, Ali's words [stated, NOT confirmed, his reading pending, 51898443]: v1 is charged by its distance; if v2 is within 1 km of v1, add 25%; if farther, charge per distance; and so on. The distance is measured vendor to vendor, from the previous vendor [AGREED, 51902975]. The step is 25% of the base per added vendor: v1 is the base, v2 takes +25%, v3 another +25%, "just it" [AGREED, 51919608]. Beyond 1 km between vendors, the charge is the per-km rate on the vendor-to-vendor gap plus the 25% step [AGREED, Ali chose option B, 51938736]. The rest stays PROPOSED until Ali answers (Q45).
   - Additive [SPEC PICK default]: fee = base + (n - 1) x base x pct. Example: base 2500, 3 vendors, 25%: 2500 + 2 x 625 = 3750 [37.50].
   - Compounding [A/B setting, AGREED]: fee = base x (1 + pct) to the power (n - 1). Same example: 3906.25 [39.06 as given in the spec] (the delivery fee rounds down by default, up if the dashboard option is set [AGREED]).
   - Which vendor's fee is the base when fees differ: MOOT, the base and mode are global (Q4, Q46). How the fee is split over parts: OPEN (Q5). Out of range inside a multi-vendor cart: OPEN (Q6).
7. A cart cannot mix a platform-rider vendor and an own-rider vendor [SPEC PICK, version one].
8. The delivery fee, the formula used and the out-of-range flag are saved on the order [AGREED].

## 2. Promos and order total

1. Two sources: vendor promo and platform promo (Ali) [AGREED]. A vendor promo discounts only that vendor's own products and may also promote delivery [AGREED]. A platform promo applies to the delivery fee, or to products too [AGREED]. Ali approves both kinds of vendor promo before they go live [AGREED].
2. Types: percent, fixed amount, free delivery [SPEC PICK, delegated by Ali 51992654]. The creator pays: vendor promo by the vendor, platform promo by Ali [SPEC PICK, delegated by Ali 51992654]. One code per order [AGREED, Ali 51989885, "as you said 3"]. A code can be single use per customer or reusable until the promo period ends, chosen per promo in the promo config [Ali 51989885]. Order: the vendor discount first, then the promo code on the new total [SPEC PICK, delegated by Ali 51992654]. Each promo has an optional maximum discount and an optional total use limit [SPEC PICK, delegated by Ali 51992654]. A discount never takes a total below zero [SPEC PICK, delegated by Ali 51992654].
3. Total payable = items total (final prices for weight items) - product discount + delivery fee - delivery discount. The discount calculation follows rule 2.
4. The customer sees the delivery fee, including any higher out-of-range fee, before ordering [AGREED]. Payment is cash only [AGREED].

## 3. Commission and rider earnings

1. Ali's income is a percentage of the delivery fee, no vendor fees on day one. About 20 to 30 percent, set in the admin dashboard, one global value now [AGREED]. Default 25% [SPEC PICK, delegated by Ali 51984192].
2. Own-rider vendors pay Ali nothing and create no ledger entry for Ali [AGREED].
3. Rider earning = delivery fee minus the commission [SPEC PICK, delegated by Ali 51984192]. Vendor-linked riders earn nothing from the platform [PROPOSED, not yet confirmed by Ali].
4. Illustration with commission 20% (sample value, not Ali's): fee 3750, commission 750, rider earns 3000.
5. When a platform promo covers the delivery fee, the commission is taken from the original fee [SPEC PICK, delegated by Ali 51984192].

## 4. Placing an order

1. The customer must be signed in with a complete profile and not blocked. Guests cannot order [AGREED].
2. The server rechecks items, availability, vendor open state and busy mode, prices and fees. The app total is not trusted [stated in the schema plan, AGENTS.md rule].
3. The order is created with one part per vendor, each part with its own status [AGREED design]. A flagged customer's order is held before dispatch (section 7).

## 5. Dispatch and rider offers

Applies to platform-rider delivery parts. Pickup parts and own-rider vendor parts do not use it.

1. The system assigns by distance to a free, nearby rider [AGREED]. Ali's riders can carry orders from several vendors [AGREED].
2. Riders have no countdown and no offer timer. Every online rider sees every order in the list, sorted nearest first, and takes orders when they want [AGREED, Ali 51973730 and Ali 51969145]. The nearest-rider chain and the 3 km radius are removed. What happens when two riders reach for the same order is OPEN (Q52).
3. After a rider accepts, they see the customer and vendor details and can call or WhatsApp both [AGREED].
4. No alert to Ali when no rider takes an order: he watches the live board [AGREED, Ali 51973730]. Manual rider assignment from the admin dashboard stays available [AGREED, spec].
5. The old example (offer timers, nearest-rider chain, radius) was removed.
6. Own-rider vendors: their orders skip the rider list, the vendor marks on the way and delivered, and their riders see only that vendor's orders [AGREED]. A vendor-linked rider is a normal rider linked to the vendor [AGREED]. How an own-rider order reaches a specific linked rider: OPEN (Q18).
7. Dispatch start [AGREED, Q14]: when the vendor accepts for orders that need preparation, at order placement for orders that need none; what needs preparation is set by the vendor per product [AGREED, Q48]; a vendor part with both kinds of product starts at vendor acceptance [AGREED, Q49]. Multi-vendor start: first vendor accepts [AGREED, Q19].

## 6. Cancel and unavailable items

1. Customer cancel: whole order only, no partial cancel [SPEC PICK, version one non-goal]. Allowed for 5 minutes (`cancel_window_min`) or until the vendor accepts, whichever comes first [AGREED, spec]. Markets and supermarkets use the same rule [AGREED].
2. After that, the Help button opens Ali's WhatsApp with the order number filled in. Ali handles refunds. No money moves in the app [AGREED].
3. Item runs out after the order: the vendor marks it unavailable (instant [AGREED]) and the customer is told. The item is cancelled after 3 minutes, the rest of the order continues, no customer decision [AGREED, Ali 51969145, Q22]. This replaces the earlier "customer confirms or cancels that part".
4. Vendor rejection in a multi-vendor order: the customer chooses to continue with the others or cancel all [AGREED, Q21]. Multi-vendor customer cancel: allowed while at least one vendor has not accepted [SPEC PICK, delegated by Ali, Q20].
5. Every status change is saved as an event and sends a push [AGREED].

## 7. Refusals, flags and the confirmation call

1. A customer who does not take the order pays the delivery fee [AGREED]. Ali's guidance (51980875): if the item can be returned the customer pays the delivery fee; if it is like food it cannot be returned and the restaurant is not refunded again. Rules [SPEC PICK, delegated by Ali 51980875]:
   - Returnable item (needs preparation off): the rider brings it back to the vendor, the vendor loses nothing, the customer owes the delivery fee.
   - Non-returnable item (needs preparation on, like food): the customer owes the food plus the delivery fee; the platform pays the vendor in full.
   - The rider earns as normal in both cases (fee minus commission, Q11).
   - The debt sits on the customer's account in the ledger and must be settled before their next order. Admin can waive it from the dashboard.
   - A mixed cart: each item follows its own rule.
   - Returnable versus non-returnable is the needs-preparation switch [AGREED, Q53].
2. The system flags a customer after 2 refusals (`refusal_flag_count`) inside a rolling 90 days (`refusal_window_days`), both dashboard settings [AGREED flag count; window SPEC PICK, delegated by Ali 51980875].
3. Ali sees the flag and decides whether to block the customer [AGREED].
4. Flagged customers need a confirmation call from Ali before the order is dispatched [AGREED]. The order also stays hidden from the vendor until Ali approves, so the vendor never starts preparing at risk [SPEC PICK, delegated by Ali 51980875].
5. Example: customer refuses order 1 (count 1) and order 2 (count 2, flagged). Order 3 waits for Ali's call before dispatch.

## 8. Scheduled orders

1. Scheduled orders are in version one and are important to Ali [AGREED].
2. Same day only [AGREED]. The window is the whole day: the customer can pick any time later the same day [AGREED]. Same day means the date in Africa/Cairo.
3. If the vendor is closed at the chosen time, the app tells the customer [AGREED]. Block or offer another time: OPEN (Q31).
4. Dispatch timing, cancel rule, earliest time, vendor visibility and alert clock: OPEN (Q28 to Q33). Proposals told to Ali and not confirmed: dispatch about 30 minutes before, free cancel until 1 hour before.
5. Illustration only if the proposals are confirmed: chosen time 15:00 gives dispatch at 14:30 and free cancel until 14:00.

## 9. Pickup orders

1. The customer can collect the order from the vendor branch themselves [AGREED]. No rider, no dispatch, no delivery fee [AGREED].
2. The customer pays the vendor at the branch, and no ledger entries are written for pickup [AGREED].
3. Status steps, cancel rule, no-shows and multi-vendor pickup: OPEN (Q34 to Q37). The steps are configuration, so changing them needs no rebuild [AGREED design].

## 10. Weight items

1. The vendor sets the weight options a customer can buy, typically 125 g, 250 g, 500 g and 1 kg [AGREED].
2. The shop confirms the final weight, the price updates before delivery, and the customer pays that final price in cash [AGREED]. The vendor's final weight and price stand, with no approval limit [AGREED]. The customer sees the final price before delivery [AGREED].
3. Estimate = price per kg x grams / 1000. Example: rice at 4500 per kg [45.00], 3000 g: 13500 [135.00]. Final weight 3200 g: 4500 x 3.2 = 14400 [144.00], so 900 [9.00] more. With a 2500 fee the total goes from 16000 [160.00] to 16900 [169.00].
4. A customer who refuses at the door follows the refusal rule [AGREED].
5. Open: until when the shop may change the weight, how it is displayed, promo on final or estimate: Q38 to Q40.

## 11. Cash ledger and settlement

1. A cash ledger is in version one [AGREED]. Each rider owes Ali the cash collected, minus their earnings [AGREED]. Each restaurant is owed its food total [AGREED].
2. An admin screen settles both riders and vendors [AGREED]. Reports show orders per day, delivery fees, rider cash owed and vendor totals [AGREED].
3. Entries are never edited, only corrected by a new entry [stated in the schema plan, told to Ali].
4. Own-rider vendor parts and pickup parts write no ledger entries [AGREED].
5. Illustration with a 20% commission sample (25% is the default, 20% only keeps the numbers round): items 20000, fee 2500, no promo, total collected 22500. Commission 500, rider earns 2000. The rider owes Ali 22500 - 2000 = 20500. The vendor is owed 20000. Ali keeps 20500 - 20000 = 500, which is the commission.
6. Rider account deletion with unsettled cash: OPEN (Q41).

## 12. Vendor alerts

1. If an order is not accepted in 2 minutes (`vendor_alert_min`), Ali gets an alert to call the vendor [AGREED].
2. No-rider alert: removed, Ali watches the live board [AGREED, Q50].
3. Timers run on the server, not in the phone [stated in the tech stack, AGREED].
4. Repeat behavior: OPEN (Q42).

## 13. Vendor edits and approvals

1. Vendors can edit menu and prices, and changes go live only after admin approval [AGREED].
2. Vendors set opening hours and preparation time [AGREED], and can pause new orders with busy mode [AGREED]. Branches have their own hours, phones, location and prep time [AGREED].
3. Marking an item sold out or available again is instant [AGREED].
4. Vendor promos need Ali's approval before they go live [AGREED].

## 14. Settings each rule reads

| Rule | Settings keys |
| --- | --- |
| Fee | `distance_factor` (1.3), `fee_formula` (additive or compounding), `extra_vendor_fee_pct` (25), `delivery_fee_rounding` (down by default, up as option), `per_km_rate`, `multi_vendor_cart_enabled`, `max_vendors_per_cart` (3 or 5), `out_of_range_rule`; `delivery_fee_mode` (flat by default), `base_delivery_fee`, `vendor_gap_km` (1). The out-of-range distance waits for Q3. |
| Commission | `commission_pct` (about 20 to 30, one global value) |
| Refusals | `refusal_flag_count` (2), `refusal_window_days` (90) |
| Dispatch | `unavailable_item_cancel_min` (3). No radius, offer count, offer timer or no-rider alert setting [AGREED, Q50, Q51]. |
| Alerts | `vendor_alert_min` (2) |
| Cancel and refusal | `cancel_window_min` (5), `refusal_flag_count` (2) |
| Help | `help_whatsapp_number` |
| Scheduled | keys wait for Q28 to Q33 |
