# Marketak (ماركتك) business rules v1

Plain numbered steps with worked examples. No code. Source: `docs/spec-v3.1.md` and `docs/schema-v1.md`. Ali asked for no assumptions (3 Dec 2026), so this file only states what he agreed or what he delegated to us in the spec. Everything else is an open question with no default.

Tags:
- AGREED: Ali said or confirmed it.
- SPEC PICK: Ali delegated the choice ("choose the best") and it is in spec v3.1 as MY PICK. Ali can still change it.
- PROPOSED: told to Ali in chat, not confirmed by him. Shown only so the question is concrete. Not a rule until he says yes.
- OPEN: needs Ali. Nothing is assumed and no default is applied.
- NOT BUILT: agreed or picked, but the product does not do it yet. The section says what the product does instead.

Where the built product does something this file does not describe, the section says so and names the difference instead of smoothing it over. The vendor side means the vendor dashboard in `web/` and the server functions it calls.

Numbers in examples are illustrations. Every number in a rule is a setting (section 12), never hardcoded [AGREED]. Money is whole piasters (100 = 1 EGP) [stated in the schema plan]. Delivery fee rounding: down by default, up is a dashboard option [AGREED, 51919608]. Rounding of other money is nearest, half up [AGREED, 51938736], so examples avoid cases that need it, except the two the spec itself gives.

## 0. Open questions, grouped by rule

**Rounding (all money)**
- Q1. CLOSED: delivery fee rounds down by default, up as a dashboard option [AGREED, 51919608]. All other money (commission, rider earnings, promos, weight items) rounds to the nearest, half up [AGREED, Ali chose option A, 51938736].

**Delivery fee (section 1)**
- Q2. CLOSED: per-km mode is base plus a per-km rate; the minimum fee is the flat base; the base is one global dashboard value, no per-vendor override [AGREED, 51919608, 51933548, 51938736].
- Q46. CLOSED [SPEC PICK, delegated by Ali 51943159]: the fee mode is one global setting, no per-vendor fee mode, flat fee or per-km value.
- Q3. DEFERRED by Ali (51933548): the out-of-range distance will be decided after he studies the map. Not assumed, not blocking; it is a setting with no value yet.
- Q4. MOOT: the base is one global value (Q2) and the mode is global (Q46), so every vendor in a cart has the same base for the +25% step.
- Q5. CLOSED [SPEC PICK, delegated by Ali 51996583]: the delivery fee is not split between vendor parts. It is one amount on the order (the last figure, Q43). Commission, the rider earning and the ledger entries are written once per order, not per part. Vendors are owed only their food.
- Q6. CLOSED [SPEC PICK, delegated by Ali 51996583]: the out-of-range extra (Q44) is added once to the order total, for the vendor part that is out of range, and is never multiplied by the vendor steps. Two parts out of range add two extras.
- Q44. CLOSED [SPEC PICK, delegated by Ali 51996583]: per-distance replaces doubling as the out-of-range rule (Ali: out of range adds a fee by distance). Extra = `out_of_range_per_km_rate` x the km beyond the range; the rate defaults to `per_km_rate`. Doubling stays as a dashboard option (`out_of_range_rule`: per_distance by default, or double). The range itself is Q3, deferred by Ali: until he sets `delivery_range_km` no order counts as out of range.
- Q45. CLOSED. Settled earlier [AGREED]: distance is vendor to vendor from the previous vendor; the step is 25% of the base; beyond 1 km the charge is the per-km rate on the whole gap plus the 25% step; the 1 km is the setting `vendor_gap_km`; the whole gap is charged (no free first km) and the 1.3 factor applies to the gap [SPEC PICK, delegated by Ali 52047441]. The first vendor's fee is the base plus the per-km rate on its distance to the customer [SPEC PICK, delegated by Ali 51996583].

**Estimated time and popularity (tracking and home, tasks 5.12, 5.5)**
- Q-J. CLOSED [SPEC PICK, delegated by Ali 51996583]: the estimated delivery time is vendor preparation time plus travel time (distance x `distance_factor` divided by `eta_speed_kmh`, setting, default 25), shown as "about X min"; "Popular near you" ranks vendors by orders in the last `popular_window_days` (30) within the customer's area; the vendor page shows the fee as "from X" until the address is known. All dashboard settings. Full entry also in tasks.md.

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
- Q14. Settled [AGREED, Ali 51950067 and 51953592]: for orders that need preparation, dispatch starts when the vendor accepts; for orders that need no preparation, the rider can be sent straight away, at order placement. BUILT DIFFERENTLY: a prepared part reaches riders at ready, not at accept. Section 5 item 7.
- Q48. CLOSED: each product has a "needs preparation" switch that the vendor sets [AGREED, Ali chose option B, 51957401].
- Q49. CLOSED [SPEC PICK, delegated by Ali 51996583]: in a multi-vendor order, a part that needs no preparation counts as accepted at placement, so the rider can be sent at once to that vendor first; the other part follows when its vendor accepts (Q19). A single part with both kinds of product starts at vendor acceptance (AGREED earlier).
- Q15. MOOT: every online rider sees every order (Q51), so "free rider" no longer decides who gets an offer.
- Q16. MOOT: the list is sorted nearest first, no one is offered an order first (Q51).
- Q17. SUPERSEDED by Q51: there is no radius step, every online rider sees every order.
- Q18. CLOSED [SPEC PICK, delegated by Ali 51996583]: own-rider vendors: only that vendor's linked riders see its orders, and any of them can take one (first to take it wins). The vendor can also assign a specific linked rider.
- Q19. CLOSED [AGREED, Ali 51970964]: in a multi-vendor order with platform delivery, a rider is sent when the first vendor accepts; the rider collects from that vendor, then goes on to the next, no pressure.

**Cancel and unavailable items (section 6)**
- Q20. CLOSED [SPEC PICK, delegated by Ali 51957401]: in a multi-vendor order the customer can cancel while at least one vendor has not accepted.
- Q21. CLOSED: if a vendor rejects its part of a multi-vendor order, the customer chooses to continue with the others or cancel everything [AGREED, Ali 51950067]. NOT BUILT: the choice does not exist, section 6 item 4.
- Q47. SUPERSEDED [AGREED, Ali 51969145]: riders have no countdown and no offer timer. The `offer_seconds` setting is removed. The no-rider alert time is OPEN (Q50).
- Q22. CLOSED [AGREED, Ali 51969145]: when a vendor marks an item unavailable, the customer is told and that item is cancelled after 3 minutes; the rest of the order continues, also in multi-vendor orders; the customer makes no decision. The 3 minutes is a dashboard setting `unavailable_item_cancel_min`. NOT BUILT except the switch itself, section 6 item 3.
- Q50. CLOSED [AGREED, Ali 51973730]: no alert to Ali when no rider takes an order; he watches the live board. Manual rider assignment from the admin dashboard stays available.
- Q51. CLOSED [AGREED, Ali 51973730]: every online rider sees every order in the list, sorted nearest first. This replaces the nearest-rider chain and the 3 km radius.
- Q52. CLOSED [SPEC PICK, delegated by Ali 51996583]: once a rider takes an order it leaves the list for the others; one rider per part. Admin can reassign from the live board, and the reassignment stops at pickup: once a bag is picked up or on the way the cash it collects follows the rider holding it, so the admin's call is refused rather than moving it (`admin_assign_rider`).

**Refusals (section 7)**
- Q23. CLOSED [SPEC PICK, delegated by Ali 51980875]: the customer's debt sits on their account in the ledger and must be settled before their next order; admin can waive it from the dashboard. The debt half is built and blocks the next order (`place_order:outstanding_debt`); the waive half is not, and no dashboard control records one (see `docs/open-items.md`).
- Q24. CLOSED. Ali's guidance (51980875, as relayed): if the item can be returned the customer pays the delivery fee; if it is like food it cannot be returned and the restaurant is not refunded again. Picks [SPEC PICK, delegated by Ali 51980875]: a returnable item goes back to the vendor, the vendor loses nothing, the customer owes the delivery fee. A non-returnable item: the customer owes the food plus the delivery fee, and the platform pays the vendor in full so the vendor is not hurt. A mixed cart: each item follows its own rule.
- Q53. CLOSED [AGREED, Ali 51984192, "yes as you decided"]: returnable means needs preparation is off, non-returnable means it is on; one switch, no separate returnable switch.
- Q25. CLOSED [SPEC PICK, delegated by Ali 51980875]: the rider earns as normal on a refused order. The amount follows Q11.
- Q26. CLOSED [SPEC PICK, delegated by Ali 51980875]: refusals count inside a rolling 90 days (`refusal_window_days`); flag at 2 refusals (`refusal_flag_count`, flag count AGREED earlier). Both are dashboard settings.
- Q27. CLOSED [SPEC PICK, delegated by Ali 51980875]: a flagged customer's order waits for admin approval before the vendor starts preparing, so the vendor never cooks at risk. The vendor does not see it until Ali approves.
- Q56. DECIDED, NOT BUILT [AGREED, Ali 9 Dec 2026]: when a non-returnable part is refused on an order that had a platform promo, the promo follows the refused food. Worked example: 100 of food from vendor A and 100 from vendor B, 20 delivery, a 10% platform-funded promo on food. At checkout the customer pays 200 (200 of food less the 20 promo, plus 20 delivery) and the platform funds 20. Vendor B refuses and its food cannot be resold. The decided rule: the customer still pays 200, so B's refused food charge drops that part's promo share (90, not 100); B is still owed its full 100; the platform covers the 10 gap and its promo cost stays 20. Not chosen: charge the full 100 and book no promo on the refused food (customer pays 210, platform funds 10), which is cheaper for the platform but charges above the checkout price for food the customer never got. Today's code does neither: it charges the customer 210 and still books the 20, so the customer loses the discount and the platform pays it anyway. That is the bug this rule is about. Not built, and no test pins it until it is: `record_refusal_ledger` charges the refused part's full item totals, and `record_delivery_ledger` books `promo_cost` over every part whatever its status.

**Scheduled orders (section 8)**
- Q28. CLOSED [SPEC PICK, delegated by Ali 51996583]: a scheduled order appears in the rider list `scheduled_dispatch_lead_min` (30) minutes before the chosen time, once the vendor has accepted. Dashboard setting.
- Q29. CLOSED [SPEC PICK, delegated by Ali 51996583]: the customer cancels free until `scheduled_free_cancel_before_min` (60) minutes before the chosen time. After that the Help button opens Ali's WhatsApp with the order number (same as any late cancel). Dashboard setting.
- Q30. CLOSED [SPEC PICK, delegated by Ali 51996583]: the earliest time a customer can choose is `scheduled_min_lead_min` (60) minutes from now. Dashboard setting.
- Q31. CLOSED [SPEC PICK, delegated by Ali 51996583]: the customer cannot pick a time when the vendor is closed (blocked).
- Q32. CLOSED [SPEC PICK, delegated by Ali 51996583]: no scheduling after midnight: same day only (Africa/Cairo date), so the latest time is 23:59 on the same day, whatever the vendor's hours.
- Q33. CLOSED [SPEC PICK, delegated by Ali 51996583]: the vendor sees a scheduled order right away, with its time. Its vendor alert clock starts at `release_at` = chosen time minus `scheduled_vendor_release_min` (60), not at placement. Dashboard setting.

**Pickup (section 9)**
- Q34. CLOSED [SPEC PICK, delegated by Ali 51996583]: pickup steps are configuration: placed, accepted, preparing, ready for pickup, collected. A pickup order with no product that needs preparation skips preparing.
- Q35. CLOSED [SPEC PICK, delegated by Ali 51996583]: pickup cancel rule is the same as delivery: 5 minutes (`cancel_window_min`) or until the vendor accepts, whichever comes first. AMENDED 27 Dec 2026 [Ali]: the window is retired for pickup as well, so the pickup rule is the shop's acceptance and nothing else (0363, section 6.1).
- Q36. CLOSED [SPEC PICK, delegated by Ali 51996583]: if a customer does not collect, the vendor marks it not collected after `pickup_hold_min` (60) minutes from ready. It counts as a refusal for the flag, writes no ledger entry (pickup writes none [AGREED]), and the platform pays nothing to the vendor.
- Q37. CLOSED [SPEC PICK, delegated by Ali 51996583]: pickup is allowed only in a single-vendor cart in version one. Setting `pickup_multi_vendor_enabled` (off).

**Weight items (section 10)**
- Q38. CLOSED [SPEC PICK, delegated by Ali 51996583]: the shop can change the final weight and price until the rider picks the order up (for pickup orders, until it is marked ready). After that it is locked.
- Q39. CLOSED [SPEC PICK, delegated by Ali 51996583]: the customer gets a push and sees the final price on the order screen; the rider sees the updated amount to collect on the order screen. Every change is saved in the price event history.
- Q40. CLOSED [SPEC PICK, delegated by Ali 51996583]: a percent promo on a weight item is calculated on the final price. Until the shop confirms the weight it is shown on the estimate.

**Cash ledger (section 11)**
- Q41. CLOSED [SPEC PICK, delegated by Ali 51996583]: a rider with unsettled cash cannot delete the account until it is settled. Admin settles from the settlement screen first.

**Alerts (section 12)**
- Q42. CLOSED [SPEC PICK, delegated by Ali 51996583]: the 2 minute vendor alert repeats every `vendor_alert_repeat_min` (2) minutes until the order is accepted or Ali acts. Dashboard setting.

## 1. Delivery fee

1. Distance = straight-line km between the vendor branch and the customer pin, times `distance_factor` (1.3) [AGREED]. Example: 2.0 km straight line gives 2.6 km.
2. The fee mode (flat or per-distance) is one global dashboard setting, flat by default [SPEC PICK, delegated by Ali 51943159]. This replaces the earlier "set per vendor" rule, which Ali had agreed before he chose one global base fee.
3. Flat mode is an option and the default one [AGREED, Ali 3 Dec, 51898443]: the part fee is the global base fee. Example: 2500 [25.00].
4. Per-distance mode is an option, priced by km, for example 5 per km [AGREED as stated by Ali, 51898443]. Formula: base plus a per-km rate; the per-km rate is a dashboard setting, not hardcoded [AGREED, Ali 51919608]. The minimum fee is the flat base [AGREED, 51933548]. The base is one global dashboard value, no per-vendor override [AGREED, 51938736]; the fee mode is global too (Q46).
5. Out of range: no order is ever blocked, the customer is told it costs more and sees the higher fee before ordering [AGREED]. The extra is a per-km fee on the distance beyond the range [AGREED as stated by Ali 51898443; rate and exact use SPEC PICK, delegated by Ali 51996583, Q44]. The range distance is DEFERRED by Ali until he studies the map (Q3), so it has no value yet.
6. Several vendors in one cart: only when `multi_vendor_cart_enabled` is on, at most `max_vendors_per_cart` (3 or 5) [AGREED]. Each added vendor raises the delivery fee by `extra_vendor_fee_pct` (25) [AGREED].
   - Ali's flat example [AGREED as stated, 51898443]: v1 is 25, v2 is 25 x 1.25, v3 is 25 x 1.50, and so on (each added vendor adds 25% of the base, additive). Asked whether the customer pays the sum or only the last figure, Ali said "the last one" [stated, 51902975]. The customer pays only the last figure as the total, not the sum (37.50 for 3 vendors) [AGREED, Ali 51907769]. The backend calculates the fee before the order is placed [AGREED, 51902975].
   - Multi-vendor with per-distance fees, Ali's words [stated, NOT confirmed, his reading pending, 51898443]: v1 is charged by its distance; if v2 is within 1 km of v1, add 25%; if farther, charge per distance; and so on. The distance is measured vendor to vendor, from the previous vendor [AGREED, 51902975]. The step is 25% of the base per added vendor: v1 is the base, v2 takes +25%, v3 another +25%, "just it" [AGREED, 51919608]. Beyond 1 km between vendors, the charge is the per-km rate on the vendor-to-vendor gap plus the 25% step [AGREED, Ali chose option B, 51938736]. The rest stays PROPOSED until Ali answers (Q45).
   - Additive [SPEC PICK default]: fee = base + (n - 1) x base x pct. Example: base 2500, 3 vendors, 25%: 2500 + 2 x 625 = 3750 [37.50].
   - Compounding [A/B setting, AGREED]: fee = base x (1 + pct) to the power (n - 1). Same example: 3906.25 [39.06 as given in the spec] (the delivery fee rounds down by default, up if the dashboard option is set [AGREED]).
   - Base when fees differ: not needed, the base is global (Q4, Q46). The fee is not split over parts (Q5, SPEC PICK, delegated by Ali 51996583). Out of range inside a multi-vendor cart: the extra is added once for the part that is out of range (Q6).
7. A cart cannot mix a platform-rider vendor and an own-rider vendor [SPEC PICK, version one].
8. The delivery fee, the formula used and the out-of-range flag are saved on the order [AGREED].
9. An address with no map point [AGREED, Ali 15 Dec 2026, option 3]: a customer may save a typed address without a pin, so there is no distance to measure. In flat mode the fee is the base, exactly as for a pinned address. In per-distance mode, and once `delivery_range_km` is set (Q3), the order is refused with `place_order:address_no_location` instead of being priced off a point nobody gave; the customer's way out is the map. Ali can revisit this if he would rather a point-less address paid some other way.

## 2. Promos and order total

1. Two sources: vendor promo and platform promo (Ali) [AGREED]. A vendor promo discounts only that vendor's own products and may also promote delivery [AGREED]. A platform promo applies to the delivery fee, or to products too [AGREED]. Ali approves both kinds of vendor promo before they go live [AGREED].
2. Types: percent, fixed amount, free delivery [SPEC PICK, delegated by Ali 51992654]. The creator pays: vendor promo by the vendor, platform promo by Ali [SPEC PICK, delegated by Ali 51992654]. One code per order [AGREED, Ali 51989885, "as you said 3"]. A platform code can be single use per customer or reusable until the promo period ends, chosen per promo in the promo config [Ali 51989885]; a vendor code cannot, see item 5. Order: the vendor discount first, then the promo code on the new total [SPEC PICK, delegated by Ali 51992654]. Each promo has an optional maximum discount and an optional total use limit [SPEC PICK, delegated by Ali 51992654]. A discount never takes a total below zero [SPEC PICK, delegated by Ali 51992654].
3. Total payable = items total (final prices for weight items) - product discount + delivery fee - delivery discount. The discount calculation follows rule 2.
4. The customer sees the delivery fee, including any higher out-of-range fee, before ordering [AGREED]. Payment is cash only [AGREED].

5. What the vendor dashboard does with a code [built, and narrower than this section]:
   - A vendor creates a code and it is saved as a draft. Switching it on submits it, and it waits as pending. Only an admin approves or rejects it, and the vendor's own call can never write it live. Switching a live code off puts it back to draft and clears the approval, so it cannot come back live without a second approval. A code whose last day has passed cannot be submitted.
   - A vendor code is products only. A free-delivery code, and a code that also discounts delivery, are refused on the form with one message. So the "may also promote delivery" half of rule 2.1 is not available to a vendor today, and the refusal is deliberate: a vendor-funded delivery discount has no booking behind it yet.
   - A vendor code is single use per customer. The reuse choice, the maximum discount and the total use limit are the admin's, and a vendor code carries none of the three.
   - A vendor cannot change a code's terms after it is created. It can switch it off and create another.
   - The vendor screen shows where each code stands and how many orders used it. The approver's name comes back from the server and is not drawn yet. A live code cannot be edited into a different offer behind the approval.

6. A vendor promo is paid by the vendor, and the ledger already does it that way: the vendor is credited the food total minus the vendor-funded discount. A platform-funded promo never reduces what the vendor is owed.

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

1. The system does NOT assign by distance to a free, nearby rider: that was [AGREED] and is SUPERSEDED 3 Dec (Ali 51973730). Item 2 below is the dispatch rule: the order sits in a list every online rider can see, and the first rider to take it gets it. Ali's riders can carry orders from several vendors [AGREED].
2. Riders have no countdown and no offer timer. Every online rider sees every order in the list, sorted nearest first, and takes orders when they want [AGREED, Ali 51973730 and Ali 51969145]. The nearest-rider chain and the 3 km radius are removed. Once one rider takes an order it leaves the list for the others; admin can reassign [SPEC PICK, delegated by Ali 51996583, Q52], up to the moment the bag is picked up, because from then on the cash it collects belongs to the rider carrying it.
3. After a rider accepts, they see the customer and vendor details and can call or WhatsApp both [AGREED].
4. No alert to Ali when no rider takes an order: he watches the live board [AGREED, Ali 51973730]. Manual rider assignment from the admin dashboard stays available [AGREED, spec].
5. The old example (offer timers, nearest-rider chain, radius) was removed.
6. Own-rider vendors: their orders skip the rider list, the vendor marks on the way and delivered, and their riders see only that vendor's orders [AGREED]. A vendor-linked rider is a normal rider linked to the vendor [AGREED]. Only linked riders see the order and the first to take it wins; the vendor can also assign one [SPEC PICK, delegated by Ali 51996583, Q18].
   Half built. The vendor's own steps work from the dashboard: ready, then picked up, then on the way, then delivered, and the board keeps the card in an out column until it lands. The linked-rider half does not exist: a rider linked to a vendor is refused by the rider pool outright, sees none of that vendor's orders, and no screen offers to assign one. So an own-rider vendor delivers its own orders by pressing the steps itself, and its linked riders are rider accounts with nothing to do.
7. Dispatch start [AGREED, Q14]: when the vendor accepts for orders that need preparation, at order placement for orders that need none; what needs preparation is set by the vendor per product [AGREED, Q48]; a vendor part with both kinds of product starts at vendor acceptance [AGREED, Q49]. Multi-vendor start: first vendor accepts [AGREED, Q19].
   Built differently on the prepared path, and the customer feels the difference: a part that needs preparation reaches riders when the vendor marks it ready, not when the vendor accepts. A part with nothing to prepare is accepted by the system at placement and reaches riders then, which matches Q14 for those parts, and a part holding both kinds of product waits for ready. So on a prepared order the ready tap, not the accept tap, is what puts the bag in the rider list. That is a builder pick nobody has ruled on: Q14 above is still the agreed rule, and the question for Ali is whether riders are sent at acceptance or at ready.

Rider accounts and the rider's own switches, because dispatch depends on who is on the list:

8. Driver mode is a request Ali approves in the dashboard, or an access code he makes there. A code carries a use count and an expiry, grants rider only and never admin, and revoking it stops future uses without touching a rider already approved. A code does not overturn a refusal or a revoke: those need Ali's restore [AGREED]. The request row and the code field sit behind a dashboard switch and can be off [AGREED].
9. A request needs a phone number Ali can ring. A person he turned down can ask again a day after the decision, and can cancel a request he sent [AGREED; the day itself is a build value].
10. Online means on a shift. Starting a shift puts the rider online, going offline is a break inside the shift, and ending the shift is refused while a delivery he holds is unfinished. One shift is open at a time. Unsettled cash does not stop a rider ending a shift [AGREED: the period is what the cash is settled against, so it has to be able to close].
11. How many orders one rider may hold at once is a setting (`rider_max_active_claims`, 1 to 10), and the build starts at one, so a claim is refused while an order is in flight [OPEN, Ali has not ruled on it].
12. A rider who cannot run a job he took hands the whole order back before pickup and it returns to the open list. After pickup it is a support call, because the cash is in his hand and the ledger is about to be written. Handing back is not a status change, so the customer is not told [AGREED, Ali]. Because the vendor's reject guard is the rider and not the status, a ready bag that comes back reopens that window.

## 6. Cancel and unavailable items

1. Customer cancel: whole order only, no partial cancel [SPEC PICK, version one non-goal]. Allowed for 5 minutes (`cancel_window_min`) or until the vendor accepts, whichever comes first [AGREED, spec]. Markets and supermarkets use the same rule [AGREED].
   COPY, 27 Dec 2026: the closed row names the reason it is closed, and there are two of them. A shop's acceptance reads "The shop has your order. To cancel, message us." A rider carrying the food reads "The order is on its way. To cancel, message us." Same shape and the same closing clause as Ali's sentence, split because telling a customer the shop has their order while the bag is on a bike is false about their own order.
   AMENDED 27 Dec 2026 [Ali]: the window is retired. An order is cancellable until a shop accepts it and nothing else closes it (`0363_a_cancel_ends_when_the_shop_takes_it.sql`). The five minutes above stays here as the record of what it replaced: `cancel_window_min` is still seeded, still on the dashboard, and no longer decides anything. The multi-vendor rule is unchanged - one shop accepting does not close the order, every shop accepting does (Q20). A scheduled order stays cancellable until a shop has actually seen it, which is when its board takes it.
2. After that, the Help button opens Ali's WhatsApp with the order number filled in. Ali handles refunds. No money moves in the app [AGREED]. Built as two controls from one setting: Call and WhatsApp, both from `help_whatsapp_number`, and a build with no number configured draws neither.
3. Item runs out after the order [AGREED, Ali 51969145, Q22]: the vendor marks it unavailable (instant), the customer is told, and the item is cancelled after 3 minutes (`unavailable_item_cancel_min`), with the rest of the order continuing and no customer decision. This replaces the earlier "customer confirms or cancels that part".
   NOT BUILT, all of it except the switch: marking an item unavailable only stops it being ordered again. No order line is marked unavailable, nothing is cancelled on a timer, and the customer is not told. `unavailable_item_cancel_min` is a setting nothing reads, and a line can only be cancelled by cancelling the whole order. The vendor's routes today are to reject the whole part while no rider is assigned, or to ask Ali to cancel the order.
4. Vendor rejection in a multi-vendor order: the customer chooses to continue with the others or cancel all [AGREED, Q21]. Multi-vendor customer cancel: allowed while at least one vendor has not accepted [SPEC PICK, delegated by Ali, Q20].
   NOT BUILT for the choice: a rejected part ends at rejected and the rest of the order stands. Nothing in the app asks the customer to continue or to cancel all, so a two-vendor order with one rejection carries on without a word.
   The rejection itself is built and wider than "new orders only": a vendor may reject from placed, accepted, preparing or ready, while no part of that order carries a rider. Once a rider is on the order the vendor's window is closed, and an admin cancel is the only door left - and that door closes too once the bag is picked up. From `picked_up` or `on_the_way` `admin_cancel_order` is refused with `admin_orders:past_pickup` (`0313_a_cancel_cannot_take_a_bag_the_rider_holds.sql`): the bag is in the rider's hands and the customer's cash is about to be, so a cancel would leave the trip he earned, the cash he is carrying and the shop's food with nobody paying them. That state is settled by the refusal door instead (`order_part_outcome`, 0214), which pays the rider, charges the customer what the item rule says, pays the shop in full, and records the refusal on that part. AMENDED 28 Dec 2026: this row read "only an admin can cancel", which sounds like an admin always can. The server has refused it after pickup since 0313 (24 Dec 2026), so the row now says what the server does, and the e2e leg H asserts the refusal rather than the cancel.
5. Every status change is saved as an event and sends a push [AGREED].

## 7. Refusals, flags and the confirmation call

1. A customer who does not take the order pays the delivery fee [AGREED]. Ali's guidance (51980875): if the item can be returned the customer pays the delivery fee; if it is like food it cannot be returned and the restaurant is not refunded again. Rules [SPEC PICK, delegated by Ali 51980875]:
   - Returnable item (needs preparation off): the rider brings it back to the vendor, the vendor loses nothing, the customer owes the delivery fee.
   - Non-returnable item (needs preparation on, like food): the customer owes the food plus the delivery fee; the platform pays the vendor in full.
   - The rider earns as normal in both cases (fee minus commission, Q11).
   - The debt sits on the customer's account in the ledger and must be settled before their next order. Admin can waive it from the dashboard: decided, not built. Nothing in the dashboard records a waiver today, so a customer with an unpaid refusal cannot order again until it is settled (Q23).
   - A mixed cart: each item follows its own rule.
   - Returnable versus non-returnable is the needs-preparation switch [AGREED, Q53].
2. The system flags a customer after 2 refusals (`refusal_flag_count`) inside a rolling 90 days (`refusal_window_days`), both dashboard settings [AGREED flag count; window SPEC PICK, delegated by Ali 51980875].
3. Ali sees the flag and decides whether to block the customer [AGREED].
4. Flagged customers need a confirmation call from Ali before the order is dispatched [AGREED]. The order also stays hidden from the vendor until Ali approves, so the vendor never starts preparing at risk [SPEC PICK, delegated by Ali 51980875].
5. Example: customer refuses order 1 (count 1) and order 2 (count 2, flagged). Order 3 waits for Ali's call before dispatch.

6. A refused non-returnable part on an order with a platform promo: the promo follows the refused food, so the customer pays the price agreed at checkout, the vendor is still paid in full and the platform carries the promo share on the undelivered food (Q56, decided 9 Dec 2026, not built yet).

7. What is built for refusals, and what a vendor gets:
   - Only an admin can record a refusal. There is no vendor action and no rider action for it, so a vendor whose bag comes back has no way to record why.
   - The vendor is paid in full for the non-returnable food of a refused part: the ledger credits the vendor the refused food as its own entry, beside the customer's debt of the same amount. The delivery fee, its commission and the rider's earning are charged once per order, by whichever path ledgers first.
   - A returnable item is credited nothing extra. It goes back to the vendor, who keeps it, so the vendor loses nothing.
   - The vendor dashboard has no refused list. A refused part reaches the vendor as a cancelled part with no items, counted in the day's lost total, while the payouts screen credits the refused food, so the two screens disagree about the same order and neither one says why.

## 8. Scheduled orders

NOT BUILT, the whole section. The order table has a scheduled time column and the settings below exist, but nothing writes the column: checkout offers ASAP only, an order is released the moment it is placed, and the four `scheduled_*` settings are seeded and read by nothing. Every rule here is the agreed design and none of it runs; `docs/design/vendor-weight-and-scheduled-note.md` holds the shape it would take.

1. Scheduled orders are in version one and are important to Ali [AGREED].
2. Same day only [AGREED]. The window is the whole day: the customer can pick any time later the same day [AGREED]. Same day means the date in Africa/Cairo.
3. If the vendor is closed at the chosen time, the app tells the customer [AGREED] and the time cannot be chosen [SPEC PICK, delegated by Ali 51996583, Q31].
4. All values are dashboard settings [SPEC PICK, delegated by Ali 51996583]: earliest time 60 minutes from now (Q30), riders see the order 30 minutes before (Q28), free cancel until 60 minutes before and the Help button after (Q29), vendor sees it right away and its alert clock starts 60 minutes before (Q33), nothing after midnight (Q32).
5. Illustration with the default settings: chosen time 15:00, the vendor sees it at once, the vendor alert clock starts at 14:00, riders see it at 14:30 (after the vendor accepts), free cancel until 14:00.

## 9. Pickup orders

1. The customer can collect the order from the vendor branch themselves [AGREED]. No rider, no dispatch, no delivery fee [AGREED].
2. The customer pays the vendor at the branch, and no ledger entries are written for pickup [AGREED].
3. Steps are configuration, so changing them needs no rebuild [AGREED design]: placed, accepted, preparing, ready for pickup, collected [SPEC PICK, delegated by Ali 51996583, Q34]. Cancel: 5 minutes or until accepted (Q35). No-show: marked after 60 minutes, counts as a refusal, no ledger entry (Q36). Single-vendor carts only, setting off by default (Q37). All dashboard settings.
   - **Built:** the steps above, the cancel rule, no rider, no dispatch, no delivery fee, no ledger entry, and single-vendor pickup, which the cart enforces itself rather than reading `pickup_multi_vendor_enabled`.
   - **Not built:** the no-show. `pickup_hold_min` has no reader, there is no not-collected step in the pickup flow, and a ready pickup nobody collects stays open and never counts toward the refusal flag.

## 10. Weight items

NOT BUILT, the whole section. The item tables carry the weight columns and the weight options, and nothing writes a final weight. Worse than missing: the app's catalog leaves every sold-by-weight item out of the menu, and `place_order` refuses the whole order with `weight_item_not_supported` if one reaches checkout, so a market cannot sell rice by weight at all today. The one vendor action this needs does not exist, and neither does the pricing path behind it.

1. The vendor sets the weight options a customer can buy, typically 125 g, 250 g, 500 g and 1 kg [AGREED].
2. The shop confirms the final weight, the price updates before delivery, and the customer pays that final price in cash [AGREED]. The vendor's final weight and price stand, with no approval limit [AGREED]. The customer sees the final price before delivery [AGREED].
3. Estimate = price per kg x grams / 1000. Example: rice at 4500 per kg [45.00], 3000 g: 13500 [135.00]. Final weight 3200 g: 4500 x 3.2 = 14400 [144.00], so 900 [9.00] more. With a 2500 fee the total goes from 16000 [160.00] to 16900 [169.00].
4. A customer who refuses at the door follows the refusal rule [AGREED].
5. The shop can change the weight until the rider picks it up (Q38). The customer gets a push and sees the final price on the order screen, the rider sees the updated amount to collect (Q39). A percent promo uses the final price (Q40). All [SPEC PICK, delegated by Ali 51996583].

## 11. Cash ledger and settlement

1. A cash ledger is in version one [AGREED]. Each rider owes Ali the cash collected, minus their earnings [AGREED]. Each restaurant is owed its food total [AGREED].
2. An admin screen settles both riders and vendors [AGREED]. Reports show orders per day, delivery fees, rider cash owed and vendor totals [AGREED].
   What the vendor sees of its own money [built]: one read-only payouts screen, opening on one number, owed to the vendor now. It is the food of every counted order plus corrections, minus what was already paid out, and it also carries the refused food a refusal credited, named on its own line so a refusal is never read as an order he sold. There is no commission line on it, because the platform's income is a share of the delivery fee and not a cut of the food, and the screen says so in words. It says when the money comes: the vendor is paid at the end of the day (Ali, 22 Dec 2026: "he gets his money at the end of the day"). It reads the same ledger the admin settles against, so the two balances cannot disagree, and it always carries the last payout that went out, with its date and amount, so a vendor can check that last night's money arrived. There is no request-a-payout button: Marketak pays on its own schedule and the screen points at support instead. A second screen shows the day's trade for one branch: what sold, what is still open, what was lost to cancels and rejects, and how much cash the branch and its own riders took against what a platform rider carried. A third shows sales by hour, by weekday, the top items and the reject and cancel rates for today, 7 days or 30 days.
3. Entries are never edited, only corrected by a new entry [stated in the schema plan, told to Ali].
4. Own-rider vendor parts and pickup parts write no ledger entries [AGREED].
5. Illustration with a 20% commission sample (25% is the default, 20% only keeps the numbers round): items 20000, fee 2500, no promo, total collected 22500. Commission 500, rider earns 2000. The rider owes Ali 22500 - 2000 = 20500. The vendor is owed 20000. Ali keeps 20500 - 20000 = 500, which is the commission.
6. A rider with unsettled cash cannot delete the account until it is settled [SPEC PICK, delegated by Ali 51996583, Q41].

## 12. Vendor alerts

1. If an order is not accepted in 2 minutes (`vendor_alert_min`), Ali gets an alert to call the vendor [AGREED].
   What is built: a server sweep runs every minute and writes an alert row for the waiting part, repeating every `vendor_alert_repeat_min` until the part is accepted or leaves the waiting state, and the admin's stuck-orders screen shows when that alert last fired. Nothing pushes to Ali's phone. The vendor side of the same clock is the dashboard's chime, which repeats every `vendor_alert_repeat_min` while an unaccepted order is on the board, and the accept deadline printed on the card.
2. No-rider alert: removed, Ali watches the live board [AGREED, Q50].
3. Timers run on the server, not in the phone [stated in the tech stack, AGREED].
4. The alert repeats every 2 minutes (`vendor_alert_repeat_min`) until the order is accepted or Ali acts [SPEC PICK, delegated by Ali 51996583, Q42].

## 13. Vendor edits and approvals

1. Vendors can edit menu and prices, and changes go live only after admin approval [AGREED].
   What that means in the dashboard [built]: a rename, a price, a size, the preparation switch, a move to another section, an archive and a set of choices all become one pending row for the admin, and the live item does not change until it is approved. One pending change per item at a time, so a second proposal waits for the first to be decided. A queued change leaves the item where customers still see it, with a waiting mark.
2. Vendors set opening hours and preparation time [AGREED], and can pause new orders with busy mode [AGREED]. Branches have their own hours, phones, location and prep time [AGREED].
   What a vendor can actually write [built]: the week's hours and one-off closures for its branch, the branch's name and address in both languages, its phones and its preparation time, and its logo and cover picture. The branch's location and whether it is active stay with Marketak, and a vendor cannot add a second branch: both are admin work today.
   The pause is one switch for the whole vendor, not per branch, and it carries an end time, either a number of minutes or open until the vendor resumes. It ends by itself, so a closed laptop cannot leave a vendor paused all day. A paused vendor still shows as open to customers, refuses new orders, and refuses pickup orders too.
3. Marking an item sold out or available again is instant [AGREED]. An item's picture is live at once too, by Ali's decision. Those two are the only vendor changes that skip the approval queue, they are a decision rather than an oversight, and neither should be moved into it.
4. Vendor promos need Ali's approval before they go live [AGREED]. See section 2 item 5 for what the vendor's half of that actually offers.

## 14. Settings each rule reads

| Rule | Settings keys |
| --- | --- |
| Fee | `distance_factor` (1.3), `fee_formula` (additive or compounding), `extra_vendor_fee_pct` (25), `delivery_fee_rounding` (down by default, up as option), `per_km_rate`, `multi_vendor_cart_enabled`, `max_vendors_per_cart` (3 or 5), `out_of_range_rule`; `delivery_fee_mode` (flat by default), `base_delivery_fee`, `vendor_gap_km` (1). The out-of-range distance waits for Q3. |
| Commission | `commission_pct` (about 20 to 30, one global value) |
| Fee and scheduled and pickup | `out_of_range_rule` (per_distance, or double), `out_of_range_per_km_rate` (defaults to `per_km_rate`), `delivery_range_km` (no value, Q3 deferred), `scheduled_min_lead_min` (60), `scheduled_dispatch_lead_min` (30), `scheduled_free_cancel_before_min` (60), `scheduled_vendor_release_min` (60), `pickup_hold_min` (60), `pickup_multi_vendor_enabled` (off), `vendor_alert_repeat_min` (2) |
| Refusals | `refusal_flag_count` (2), `refusal_window_days` (90) |
| Dispatch | `unavailable_item_cancel_min` (3). No radius, offer count, offer timer or no-rider alert setting [AGREED, Q50, Q51]. |
| Rider side | `rider_max_active_claims` (1 at launch, 1 to 10), `rider_location_interval_s` (30 seconds, 5 to 300), `rider_self_signup_enabled` (off: the become-a-rider row and the code field are hidden while it is off). |
| Alerts | `vendor_alert_min` (2) |
| Cancel and refusal | `cancel_window_min` (5), `refusal_flag_count` (2) |
| Help | `help_whatsapp_number` |
| Scheduled | keys wait for Q28 to Q33 |
