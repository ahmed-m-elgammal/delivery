# Marketak (ماركتك) delivery app spec, version 3.1

Product spec for Ali's multi-vendor delivery app in Egypt, built only from what Ali agreed in the Telegram conversation of 2 to 3 Dec 2026. This file records what was agreed, not what is built, and it is kept as it was written: the build in `app/`, `packages/`, `web/` and `supabase/` is what the product does, `tasks.md` says which task is built, and `docs/rules-v1.md` carries the same rules with what is built marked on each. Where the build departs from a line here, the departure is written down in `docs/open-items.md`, `docs/decisions-log.md` and the section it belongs to rather than edited into the decision itself. An entry below is marked **Not built** where the product does not do it yet and **Partly built** where it does some of it.

**Tags**
- AGREED: Ali said or confirmed it.
- MY PICK: Ali asked for the best easy-to-medium option and the assistant chose it. Each pick is a setting Ali can change.
- DEFAULT (unconfirmed): an assistant suggestion Ali did not address directly.

Anything unspecified is under Open items, not filled in.

## Basics

- **Market** [AGREED]: Egypt, one launch area: one city in North Sinai. The exact city and the service boundary are deferred (Ali, 3 Dec 2026: North Sinai governorate, then one city for now).
- **Business** [AGREED]: A real launch and Ali's main business, not a prototype.
- **App name** [AGREED]: Marketak, in Arabic ماركتك (Ali, 3 Dec 2026). Used in the app, store listings and all texts.
- **App id** [AGREED]: The Android application id is `com.jaylak.mobile` (Ali, 3 Dec 2026). The same id is used as the iOS bundle id [MY PICK, Ali did not say; confirm before the first iOS build]. The id `com.jaylak.mobile` stays and the display name is Marketak [AGREED, Ali 3 Dec 2026]. The id cannot change after the first store upload.
- **Languages** [AGREED]: Arabic and English.
- **Vendor types** [AGREED]: Restaurants, markets, supermarkets, stores selling non-prescription items such as skincare, and pharmacies selling health products. No medicine, meaning nothing that needs a doctor's recommendation or a prescription. A pharmacy is a vendor type, and it sells health products only: the shelf goods a customer can pick up and use without asking a pharmacist first, and never a medicine, whatever the vendor uploads (Ali, 26 Dec 2026, reversing his 3 Dec 2026 line that there was no pharmacy vendor type).
- **Branches** [AGREED]: A vendor can have several branches. Each branch has its own opening hours, phone numbers, location and preparation time (Ali, 3 Dec 2026). An order part names the branch it is picked up from.
- **Items sold by weight** [AGREED]: The vendor sets the options customers can buy, typically 125 g, 250 g, 500 g and 1 kg. The shop confirms the final weight, and the price is updated before delivery. The customer pays the final price in cash (Ali, 3 Dec 2026). The vendor's final weight and price stand: there is no approval limit and the customer cannot veto a higher price (Ali, 3 Dec 2026). The customer still sees the final price before delivery, and a customer who refuses the order at the door follows the existing refused-order rule. **Not built.** The tables exist and nothing sells a weight item: the app's catalog leaves every sold-by-weight item out of the menu, and the server refuses one at checkout. How the final price is shown to the customer and the rider is still open.
- **Pickup orders** [AGREED]: The customer can collect the order from the vendor branch themselves (Ali, 3 Dec 2026). No rider, no delivery fee, no dispatch, and no delivery-fee ledger or commission entry. The customer pays the vendor directly in cash at the branch, so pickup writes no ledger entries [AGREED, Ali 3 Dec 2026]. Pickup has its own status flow, kept as configuration. **Built**, for a single-vendor cart: the steps are placed, accepted, preparing, ready for pickup, collected, and the cart refuses pickup when it holds more than one vendor.
- **Scheduled orders** [AGREED]: Customers can schedule an order for a later time. Ali said this is important. Same day only: a customer can schedule only for a later time on the same day, not for another day (Ali, 3 Dec 2026). The window is the whole day: the customer can pick any time later that day (Ali, 3 Dec 2026). If the vendor is closed at the chosen time, the app tells the customer; whether it blocks that time or offers another time is open. Starting picks, unconfirmed [MY PICK]: the vendor accepts as usual, riders are dispatched about 30 minutes before the slot, free cancel until 1 hour before. **Not built.** Checkout offers ASAP only, and the settings that would drive it are seeded and read by nothing.
- **Payment** [AGREED]: Cash on delivery only on day one. Other payment systems come later.
- **Current operation** [AGREED]: Runs on WhatsApp today: about 40 to 50 orders a day, sometimes over 100, with 5 riders. Demand is already validated.
- **Riders** [AGREED]: Mainly Ali's own riders. Some vendors have their own riders.
- **Notifications** [AGREED]: Firebase push notifications for status changes.

## Roles and apps

- **One app for customers and riders** [AGREED]: A single app. A toggle switches an account into rider mode. No separate rider app.
- **Architecture** [AGREED]: MVVM with a modular structure.
- **Rider toggle** [AGREED]: Driver mode is for drivers only. It stays off for everyone until Ali approves an account as a driver. Anyone can request it, and Ali approves in the admin dashboard. Riders sign in with Google or Apple like anyone else (Ali, 3 Dec 2026).
- **Vendor dashboard** [AGREED]: One dashboard for all vendors.
- **Admin dashboard** [AGREED]: One dashboard for Ali.

## Customer flow

- **Sign-up** [AGREED]: Google or Apple only. Name, phone number and location come from the profile.
- **Guest mode** [AGREED]: Guests can browse but cannot order.
- **Before first order** [AGREED]: A new user cannot order until the profile is complete. **Built**: name, phone and an address, checked again by the server at place time. A map point on the address is not part of it: a typed address with no pin saves and orders, and the rider's card then says there is no pin and to call on arrival.
- **Finding vendors** [AGREED]: Each vendor has a profile page. Customers also search by vendor name, catalog, or product name.
- **Location** [AGREED]: Free map service for locations and distance only. OpenStreetMap for the map, customers drop a pin, and distance is straight-line distance times about 1.3. **Built**, and the pin is the normal path rather than a requirement.
- **Phone check** [AGREED]: None. The customer completes the profile and the risk on cash orders is accepted at launch, with refusal flags as the control.
- **Cart** [AGREED]: Multi-vendor carts behind a feature flag (see Feature flags). **Built and on**: the flag is a settings row, the cart holds up to 3 vendors, and the server refuses a fourth.
- **Choices and add-ons on an item** [BUILT, no agreed entry]: the build sells an item with sizes (variants) and with option groups, either one answer or several, each choice carrying its own add-on price and a per-size override. The item page shows the server's price for the line the customer configured. Nothing in the agreed spec asked for this and no open question was answered to add it; `docs/open-items.md` still carries the question, so the build is ahead of the decision here.
- **Delivery fee shown** [AGREED]: Customer sees the fee, including any higher out-of-range fee, before ordering. **Partly built.** The fee on screen is the server's figure for that address, so a higher out-of-range fee is in it, and no address is ever refused. What is missing is the sentence: nothing tells the customer the fee is higher because the address is far from the shop. The range itself has no value yet, so nothing is out of range today.
- **Order tracking** [AGREED]: Status steps only, no live map.
- **Cancel** [AGREED]: Limited. Restaurants: up to 5 minutes, or until the vendor accepts, whichever comes first. Markets and supermarkets use the same rule.
- **Cancel scope** [MY PICK]: Whole order only, no partial cancel. Allowed for 5 minutes or until the vendor accepts, whichever comes first.
- **Refused order** [AGREED]: A customer who does not take the order pays the delivery fee.
- **Item runs out after order** [AGREED]: The vendor marks it unavailable and the customer is told. SUPERSEDED 3 Dec (Ali 51969145): the item is cancelled after 3 minutes, no customer decision, the rest of the order continues. **Not built.** The setting that holds the 3 minutes is seeded and read by nothing, so the vendor can only mark the item unavailable for future orders.
- **Help** [AGREED]: A help button opens Ali's WhatsApp with the order number filled in. Ali handles refunds. No money moves in the app. **Built**, as Call and WhatsApp from one setting: the number is a dashboard value, and a build with no number draws no help control at all rather than a button that does nothing.

## Vendor flow

- **New orders** [AGREED]: The dashboard rings and shows a new-order alert. The vendor accepts or rejects.
- **Missed alert** [AGREED]: If an order is not accepted in 2 minutes, Ali gets an alert to call the vendor.
- **Menu and price edits** [AGREED]: Vendors can edit. Changes go live only after admin approval. Marking an item sold out (or available again) is instant and needs no approval [AGREED, Ali 3 Dec 2026].
- **Vendor sets** [AGREED]: Opening hours and preparation time. Nothing else was agreed.
- **Minimum order** [AGREED]: None.
- **Busy mode** [AGREED]: Vendor can pause new orders during a rush.
- **Delivery settings** [AGREED]: Set per vendor, because some vendors use their own riders.
- **Own-rider vendors** [AGREED]: Pay Ali nothing. Their orders skip the rider list. The vendor marks on the way and delivered. No cash ledger entry for Ali. Their riders see only that vendor's orders. A vendor's rider is a normal rider account (Google or Apple sign-in, driver mode approved by Ali) linked to that vendor. Orders from a linked vendor go to its linked riders, not to Ali's riders, and carry no money for Ali. The rider uses the same app as any rider (Ali, 3 Dec 2026). Not built: a linked rider cannot see those orders in the app. The rider list and the rider card refuse a vendor-linked rider, so today the vendor moves the order from the dashboard instead (`docs/open-items.md`, item 6).
- **The shop's login** [AGREED, Ali 23 Dec 2026 through main]: Adding a vendor in the admin dashboard also makes that shop's login, in the same action and already confirmed, so the vendor signs in and enters his data at once. The address is built from the shop's English name - lowercase, spaces and punctuation to underscores - then `@marketak.internal`: a reserved internal domain nobody can buy, and no mail is sent at any point. A name already taken gets a number. The admin sees the address and a generated password in the form before he confirms, to read out or hand over. The login is linked as the shop owner in the same action, and a link that fails takes the login with it. A shop that already has an owner login, or an address the admin names instead, is linked rather than given a second login. Only an admin can do this, and the role is checked on the server.
- **A shop is suspended, never deleted** [AGREED, Ali 24 Dec 2026 through main]: a shop in the admin console is taken off the app with Suspend and put back with Activate, and that is the only way a shop leaves the catalog. There is no removal, no delete and no cascade: a shop's orders, its menu and its ledger rows are never reachable from a console action, and the history that names the shop keeps naming it. A shop added by mistake is suspended and corrected (its name, type and delivery mode are editable at any time, including while it is live), not removed. Anything that would need a shop to disappear - a duplicate, a wrong entry, a closed business - is answered with Suspend. Written down because a removal was designed and built once and then withdrawn on 24 Dec; nobody should rebuild it from the console's silence.
- **Editing a shop** [AGREED, Ali 23 to 24 Dec 2026 through main]: the admin console edits a shop's Arabic name, English name, type and delivery mode at any time, live or not, because a wrong tap at creation has to be fixable without taking the shop off the app first. The short name (slug) is fixed at creation and is not editable: it is the address the shop is known by. Editing a shop never touches its login, its menu, its branches or its orders, and every edit is on the audit trail with what each field was and what it became. The types offered are the rows of `vendor_types`, not a list in code, so a type added there later can be chosen without a release.
- **Catalog setup** [AGREED]: Ali and the assistant build market catalogs from photos and price lists. Restaurant menus are photos, turned into data in bulk.

## Rider flow and dispatch

- **Accounts** [AGREED]: Any user can request driver mode. Ali approves it in the admin dashboard, and may link a rider to a vendor there. No separate rider login system (Ali, 3 Dec 2026).
- **Access codes** [AGREED]: Ali can also hand out a code that grants driver mode on the spot, for a batch of riders he has already decided on, so nobody has to be free to approve at the moment an account appears. The code is made in the dashboard with a use count and an expiry, it grants rider and nothing else (never admin), and revoking it stops future uses without touching a rider already approved. A code does not overturn a refusal or a revoke: those still need Ali's restore. The request row and the code field live behind a dashboard switch, so the whole path can be off.
- **Requests** [AGREED]: A request needs a phone number Ali can ring, and the person who sent it can cancel it. A person he turned down can ask again a day after the decision [MY PICK: the day is a build value, not Ali's number].
- **Online and shifts** [AGREED]: Riders go online or offline and start or end a shift. The cash ledger needs this. Built: starting a shift opens the period and puts the rider online in one step; a rider cannot be online without an open shift; going offline is a break inside the shift; ending the shift is refused while a delivery he holds is unfinished, and is not refused for unsettled cash; one shift is open per rider.
- **Handing an order back** [AGREED]: A rider who cannot run a job he took hands the whole order back before pickup and it returns to the open list. After pickup it is a support call, because the cash is in his hand and the ledger is about to be written. Handing back is not a status change, so the customer sees nothing.
- **Rider pushes** [AGREED]: Two per order, the two that need him to move: the order became his, and the food is ready. A second bag joining an order he already carries is a third, in its own words. Nothing else pushes.
- **Auto-assign**: SUPERSEDED 3 Dec (Ali 51973730). The system does not assign by distance. Every online rider sees every order in the list, sorted nearest first, and takes the one he wants; an admin can also assign from the live board. Authority for dispatch: `docs/rules-v1.md` section 5 item 2. Old text: The system assigns by distance to a free, nearby rider.
- **Dispatch steps** [SUPERSEDED 3 Dec, Ali 51973730: every online rider sees every order, nearest first; no chain, no radius]. Old text: Offer to the nearest free rider with a time limit. If declined or timed out, offer to the next nearest, up to 3 riders, then to the open list for all riders. CONFLICT 3 Dec (Ali 51969145): riders have no countdown, orders sit in the list. Open, see rules-v1 Q51.
- **Dispatch defaults**: removed (no radius, no offer count, no offer time), Ali 51969145 and 51973730.
- **No rider takes it**: SUPERSEDED 3 Dec (Ali 51973730): no alert to Ali, he watches the live board. Manual rider assignment from admin stays.
- **After accepting** [AGREED]: The rider sees the customer and vendor details and can call or WhatsApp both.
- **The two ends on a map** [AGREED, Ali 18 Dec 2026 through main]: The rider's order screen draws the shop's pin and the customer's pin on one map, each labelled, fitted so both are on screen at once, and each stop keeps its Directions button. It is a view of the two places and not a live one: nothing moves, no position is streamed, the map file is opened once when the screen opens and closed when it is left. A stop with no pin is said out loud rather than drawn as a map with one end on it, a map file with no tiles at these points says so with no retry to offer, and a map that fails to load offers the retry the customer side has. **Built**: `RiderStopsMap` in `packages/rider` over the map in `packages/location`.
- **Multi-vendor orders** [AGREED]: Ali's riders can carry orders from several vendors.
- **Mixed delivery** [MY PICK]: A cart mixing Ali's delivery with an own-rider vendor is blocked in version one.

## Order steps

Seven steps, confirmed by Ali (he asked for at least 5). Each step change sends the customer a push notification. [AGREED] **Built**: those seven are the seeded delivery flow, the customer's screen renders whatever steps the config returns, and a push per status change is the only thing the notification writer does.

Default steps [MY PICK, Ali to confirm names]: 1 Placed, 2 Accepted, 3 Preparing, 4 Ready, 5 Picked up, 6 On the way, 7 Delivered.

Status design [MY PICK, Ali asked for the option that needs no rebuilding and is easy to expand]: an order contains one part per vendor, and each part has its own status. The order status shown to the customer is derived from its parts. Every change is an append-only event row (status, actor, time). The steps are a configuration table (code, order, who can set it, customer text key), not a hardcoded list, so adding a step or a different flow, such as a vendor's own rider, needs no rebuild. Own-rider vendors use the same steps, set by the vendor or its linked rider.


## Delivery fees

- **Fee types** [AGREED]: Flat fee and distance-based fee, both supported. Per vendor.
- **Ali's income** [AGREED]: A percentage of the delivery fee. No vendor fees on day one. About 20 to 30 percent, set in the admin dashboard. One global value now, other options may be added later. The exact number is not fixed.
- **Multi-vendor fee** [AGREED]: Starting values 3 vendors per cart and +25% per added vendor, both settings. Each added vendor raises the delivery fee by a percentage set in settings. Example: flat base 25, then +25% for the second vendor.
- **Fee formula** [MY PICK]: Two formulas are built and switchable for A/B testing. Default: additive (each added vendor adds the percent of the base, so 3 vendors at 25 base and 25% = 37.5). Alternative: compounding (39.06).
- **Out of range** [AGREED]: No order is blocked. The customer is told it costs more.
- **Out-of-range rule** [MY PICK]: per-distance is the default: the extra is the per-km rate on the distance beyond the range, and doubling the fee is the alternative setting. Ali sets which. An earlier draft of this file had the two the other way round; the build follows the per-distance default.

## Cash ledger

- **Cash ledger** [AGREED]: In version one. Each rider owes Ali the cash collected, minus their earnings.
- **Vendor balance** [AGREED]: Each restaurant is owed its food total.
- **Settle-up** [AGREED]: An admin screen settles both riders and vendors.
- **Own-rider vendors** [AGREED]: No ledger entry for Ali.

## Promo codes

- **Two sources** [AGREED]: Promo codes can come from a vendor or from Ali as the app.
- **Vendor promo** [AGREED]: Can discount only that vendor's own products, and can also promote delivery.
- **Platform promo** [AGREED]: On the delivery fee, or on products too.
- **Approval** [AGREED]: Ali approves both kinds of vendor promo before it goes live.
- **Promo types** [DEFAULT (unconfirmed)]: Percent and fixed amounts, with an expiry and a per-customer limit. Suggested by the assistant, not addressed by Ali.
- **Who pays** [DEFAULT (unconfirmed)]: A vendor promo is paid by the vendor, taken off what Ali owes that vendor for the food. A promo on delivery that Ali approves is paid by Ali, taken off his delivery commission. Ali said he did not understand this question, so it stays a suggestion.

## Refused orders

- **Flag** [AGREED]: The system flags a customer after 2 refusals.
- **Admin decision** [AGREED]: Ali sees the flag and decides whether to block the customer.
- **Flagged customers** [AGREED]: Need a confirmation call from Ali before the order is dispatched.
- **Who records it**: Ali, from the dashboard. The rider app has no refusal outcome: a rider at a door with a refused bag calls support.

## Feature flags and settings

- **Multi-vendor cart** [AGREED]: On or off. Maximum vendors per cart is 3 or 5, chosen by Ali. Starting value 3. **Built and on** at 3 vendors.
- **Extra vendor fee percent** [AGREED]: A number in settings, not hardcoded. Starting value 25.
- **Fee formula** [MY PICK]: Additive or compounding.
- **Commission percent** [AGREED]: About 20 to 30, editable in the admin dashboard. One global value now.
- **Delivery fee mode** [AGREED]: Flat or per distance. SUPERSEDED 3 Dec: now one global setting, not per vendor (docs/rules-v1.md section 1).
- **Out-of-range rule** [MY PICK]: Double the fee, or switch to per-distance.
- **Dispatch**: no dispatch settings (radius, offer count and offer time removed, Ali 51973730).
- **No-rider alert**: removed (Ali 51973730).
- **Vendor alert** [AGREED]: Time before Ali is alerted for an unaccepted order (2 minutes).
- **Refusal flag** [AGREED]: Number of refusals before a flag (2).
- **Cancel window** [AGREED]: Minutes allowed (5 for restaurants).

## Admin dashboard, day one

- **Live orders** [AGREED]: Includes the manual rider assignment and the missed-order alert.
- **Vendors and menu approvals** [AGREED]: Approve vendor edits before they go live.
- **Riders** [AGREED]: Create accounts, see online status and shifts.
- **Cash settlement** [AGREED]: The ledger and settle-up screen.
- **Promo codes** [AGREED]: Platform promos, and visibility of vendor promos.
- **Customers and blocks** [AGREED]: Refusal flags, blocks, and the confirmation call for flagged customers. The flags and the confirmation call are built; blocks are not, and no dashboard control sets one (see `docs/open-items.md`).
- **Delivery fee settings** [AGREED]: Per vendor, plus the settings listed above. SUPERSEDED: the fee mode, base fee, per-km rate and vendor gap are one global set of settings, not per vendor (`docs/rules-v1.md` Q46); the per-vendor commission column that survives is inert for money.
- **Reports** [AGREED]: Day one: orders per day, delivery fees, rider cash owed, vendor totals.

The screens that exist today, with what each one reads and writes, are listed in
`docs/admin-dashboard-v1.md`.

## Data model outline

- **Customer**: Google or Apple identity, name, phone, location pin, profile complete flag, refusal count, flagged, blocked.
- **Vendor**: One generic entity for every vendor type (restaurant, market, supermarket, store and future kinds); the type is data, not a separate schema (Ali, 3 Dec 2026). Type, profile, opening hours, preparation time, busy mode, delivery mode (platform riders or own riders), fee settings.
- **Vendor branch**: Vendor, address, location pin, phone numbers, opening hours (split shifts and after-midnight closing allowed), preparation time.
- **Catalog item**: Vendor, name (Arabic and English), price, photo, available, approval state with pending edits. Weight items add a unit, the weight options the vendor allows and a price per unit, and none of that is orderable yet (see Basics). Sizes are variants, and choices and add-ons are option groups with their own prices.
- **Scheduled order fields** (details open): scheduled for (a time window on the same day only), accepted by vendor, dispatch start time.
- **Cart and order**: Customer, one or more vendor parts, delivery fee and formula used, promo, status, timestamps per step, cancel and refusal reason.
- **Order item**: Order vendor part, item, quantity, price, the chosen options with their prices at order time, and the unavailable flag. There is no customer confirm or cancel answer on an unavailable item: that rule was replaced by the 3 minute cancel with no customer decision.
- **Rider**: Created by admin, online state, shifts, current location, cash owed.
- **Dispatch offer**: Order, rider, sent time, answer (accepted, declined, timed out), step in the chain.
- **Cash ledger entry**: Rider or vendor, order, amount, type (collected, earned, owed, settled).
- **Promo code**: Source (vendor or platform), applies to products or delivery fee, vendor if any.
- **Settings**: Global values and per-vendor overrides; feature flags.
- **Notification**: Firebase push per status change.

## Non-goals for version one

- No medicine or prescription items. A pharmacy sells health products only, no vendor lists a medicine, and nothing in the app takes a prescription (Ali, 26 Dec 2026).
- No ratings for restaurants or riders.
- No live rider map. Status steps only, and the customer never sees a moving rider. The rider's own screen shows a still map of the two ends of his job (rider flow above); it is not a live map of anybody.
- No proof of delivery: no code, no photo and no signature. The rider marks the order delivered and the app collects nothing at the door.
- No online payments. Cash on delivery only.
- No vendor fees or subscriptions.
- No WhatsApp or SMS notifications. Push only.
- No ordering as a guest.
- No partial cancel by the customer.
- No mixed cart of platform delivery and an own-rider vendor.
- No blocking of out-of-range orders.

## Open items

Not specified in the conversation. Nothing here is assumed in the spec above.

Open details (3 Dec 2026), asked of Ali, nothing assumed:
- Scheduled orders (same day only is AGREED): confirm the starting picks (vendor accepts as usual, dispatch about 30 minutes before, free cancel until 1 hour before), and decide the cancel cutoff (the 5 minute rule does not fit), what happens if the vendor is closed at the chosen time, time slot size, and whether scheduled orders are allowed from all vendor types.
- Weight items: how the estimate and the final price are shown to the customer (before checkout, and after the shop confirms), what the rider sees and collects, and how the ledger records the final amount.
- Pickup orders (AGREED): confirm the pickup step names, how the customer pays (cash at the branch is the only method in v1), cancel rule for pickup, whether pickup is allowed with multi-vendor carts (one branch each), and whether the customer sees distance to the branch.
- Scheduled orders, closed vendor: block the closed times, or offer the next open time. Ali's answer was cut off, so this stays open.

1. Launch date: Ali did not answer. Not needed to start the build.
2. Rider share [MY PICK, Ali said "see what fits", 3 Dec 2026]: the rider earns the delivery fee minus Ali's commission percent, driven by the same commission setting (Ali's cut is a percent of the delivery fee [AGREED]). Riders linked to a vendor earn nothing from the platform. Ali confirmed on 6 Dec 2026 (Telegram 66951754): the global settings rate, snapshotted on the order, sets this split for delivery and refusal. Vendor overrides never affect it; they are reserved and unused for money. Vendors still receive food minus vendor-funded discounts, with no food commission. See `rider-money-model-v1.md` for examples and the migration boundary.
3. Promo funding and types: marked DEFAULT above. Ali said he did not understand the funding question. Needs a plainer question or a decision.
4. Rider toggle details: closed. Anyone requests driver mode and Ali approves it; sign-in is Google or Apple like everyone (Ali, 3 Dec 2026). Only the exact request screen text is left to design.
5. Legal and tax checks (registration, tax on fees, data storage rules): Ali said he will handle them.
