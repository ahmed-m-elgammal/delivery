# Maps and tracking: what we deferred, and what we chose instead

Ali's decision, December 2026: **no live tracking for now.** The app keeps time estimates and status updates as they are today. The map ideas below are recorded so they are not lost and nobody re-derives them from scratch. Sibling notes: `docs/what-we-learned-about-the-build-v1.md`, and `docs/one-rule-whoever-acts-v1.md` (open for review, not yet on main).

No dates, no owners. Each item says what it would give him, what it would need, and what the first step would be.

## What already exists, so nobody rebuilds it

- **A current rider position, written and kept fresh.** `rider_report_location` (`0176`) upserts one row per rider into `rider_locations` every `rider_location_interval_s`, seeded at 30 seconds and clamped to 5..300 both in the function and on the settings screen (`0049`). Nothing is written while the rider is offline, a fix worse than 200 m accuracy is dropped (`rider_location_max_accuracy_m()`), and a fix older than three intervals is refused as stale. It is a **current position, not a trail**: the row is updated in place, so there is no history to learn travel times from yet. The chain is live since 15 Dec (see `docs/open-items.md` item 7).
- **One reader: the rider's own claim pool.** `rider_pool` (`0109`, `0121`, `0131`, `0132`) joins the caller's own row and sorts by distance to the nearest branch. An admin read policy has existed since `0023`, but no screen reads it, so there is no dispatch map and no admin view of positions.
- **A map renderer.** `packages/location` draws pins and tiles (`pin_map.dart`, `pin_map_canvas.dart`, pmtiles with Noto families for Arabic labels) and is used by the address pin picker. The customer tracking screen does not use it.
- **A tracking screen with an estimate line.** `packages/orders/lib/src/presentation/order_tracking_screen.dart`: status line, meta, an estimate line, one card per vendor part, vendor tabs. The estimate is rendered from a backend string and is omitted when the backend sends none, which is today's state: there is no ETA function. The screen has no map.
- **Per-bag status, already.** `OrderPartTracking` carries its own events, `currentStep`, position and timeline, and `0162` counts `parts_delivered` so the customer hears about the first bag arriving. Status per bag is not a gap to close.
- **A radius, evaluated at placement.** `delivery_range_km` and `delivery_fee_mode` (`flat` or `per_distance`) are read in `place_order` (`0166`), which computes `distance_km` and a multi-vendor `gap_km` per leg and records `out_of_range` on the order. That is the only place a range is evaluated today: at the end of checkout, after the cart.
- **A one-tap navigate handoff, already.** `riderStopLink` (`packages/rider/lib/src/domain/rider_stop.dart`) builds a directions link to the pin, or a search link for the text address when there is no pin, and the rider cards use it. The admin dashboard builds the same link for a dropped pin. Nobody retypes an address today.
- **Prep time, already a column.** `vendor_branches.prep_time_min` exists (`0159`, `0189`) and `place_order` computes `release_at` from it.

## Deferred

### The rider on the customer's map, with a live position

**Would give him.** The thing every delivery app trains customers to expect: a moving dot and "your rider is 4 minutes away". It is also the single biggest reducer of "where is my order" calls.

**Would need.** A map on the customer tracking screen (the renderer exists, the screen does not use it); a read policy that lets a customer see the rider's position for an order they own and nothing else; realtime on that row, or a poll at the report interval; and an honest estimate, because a dot with no time attached invites more questions than it answers.

**First step.** A read function keyed on order id that returns the assigned rider's position only while that order is active, with a test proving a customer cannot read a position for an order that is not theirs. Then draw it.

**What it cannot do yet.** There is no history, so nothing can be learned from it: travel times would have to come from delivered orders (below) or from a trail that does not exist.

### The admin dispatch map

**Would give him.** Every online rider at once, who is idle and who is loaded, so dispatch stops being a list of names.

**Would need.** The admin read policy is already there (`0023`); what is missing is a query joining positions to active load counts, a screen, and a staleness indicator per rider, because a rider who went offline keeps their last row by design (`0176`) and a map that does not say "last seen 20 minutes ago" lies.

**First step.** The query and its staleness field, on the dashboard, no map: a table of online riders with distance and load answers most of the question and costs a day.

### The rider corrects a wrong pin

**Would give him.** Fewer failed deliveries from a pin dropped a street over, which is the most common address failure in Cairo.

**Would need.** A write path for a rider to move a saved address's pin (today `addresses.location` is written by the customer only), a decision on whether the correction applies to that address from then on or only to that order, and an audit of who changed what, because an address is shared by every future order.

**First step.** Decide the scope of the correction. A per-order correction is a snapshot and touches nothing shared; a per-address correction needs the audit before it needs the UI.

### Zones instead of a radius

**Would give him.** Delivery pricing that matches how the city actually works, instead of a circle around a branch.

**This one is the money cycle.** A zone changes what a customer pays and what a vendor earns, so it needs Ali's explicit decision and it is not a UI change. Note also that it is a schema and pricing change: `delivery_range_km` and `calc_delivery_fee` are the current rule, and the order snapshots the fee formula it was placed under (`0166`).

**Would need.** Zone geometry per branch, a fee per zone, and a rule for the boundaries (what happens on the line, and what happens when a zone is edited after an order was placed). Zones should be drawn from real order geography, not guessed: export the delivered orders' addresses and look at where they cluster before drawing a single polygon.

**First step.** The export, and Ali's decision on whether a zone replaces the radius or sits inside it.

### The demand heat map

**Would give him.** Where orders come from, so vendor recruiting and rider positioning stop being instinct.

**Would need.** Order history with addresses, which the data already has, and a decision about how much to aggregate so a heat map cannot be read as a list of individual customers' homes.

**First step.** Nothing until there are enough delivered orders to see a pattern; before that the map is a picture of the test fixtures.

## What we chose instead

Since the choice is estimates and status over tracking, these are the things that make that choice good rather than a placeholder.

### An honest arrival estimate

Vendor prep time plus travel time, from his own data. Prep is already a column (`vendor_branches.prep_time_min`) and already drives `release_at`. Travel has a setting waiting for it: `eta_speed_kmh`, seeded at 25 and bounded 5..100 (`0010`, `0049`), marked not live because nothing reads it yet.

Compute travel from delivered orders once there are enough of them (placed at to delivered at, against the distance the order already records), and start from a flat per-kilometre figure using `eta_speed_kmh` until then. Two constraints the app already states: there is no routing service, so the only distance available is straight line (`rider_stop.dart` says so), and the estimate must be sent localized as a rendered string, the way the tracking screen already expects it, so the number and its wording are one decision.

The screen already omits the line when the backend sends nothing. That is the right behaviour and it should stay: an invented estimate is worse than no estimate.

**Built, 16 Dec 2026.** The flat per-kilometre figure is in `0220` as `order_estimate`: preparation counted down from `vendor_branches.prep_time_min` (and ended by `ready_at`), plus straight-line distance times `distance_factor` divided by `eta_speed_kmh`, with the slowest bag deciding a multi-vendor order. It renders "about X min" in both languages, and answers with nothing - so the screen draws no line - when there is no speed setting, no pin, or nothing still moving. Learning travel times from delivered orders is still the next step, and still waits on the orders.

### A building-entrance photo on the saved address

`addresses` has label, line, phone, location and default, and no picture (`0002`). A photo of the entrance is what turns "3rd floor, above the pharmacy" into a delivery that lands.

Would need a column and a storage policy on `addresses`, plus the upload and display UI. The pattern to copy is item photos (`0194`): one picture, set by hand, public address built from the key.

### The delivery-area check before the cart

Today the only place a range is evaluated is `place_order`, which is the last thing that happens in checkout: a customer fills a cart, reaches the end, and only then learns the address is out of range. `out_of_range` is already recorded on the order (`0166`), so the fact exists; what is missing is asking it early.

Would need a read-only check the cart can call with an address, reading the same `delivery_range_km` the fee uses, so the two cannot disagree. Do not duplicate the fee formula in the cart: one function, two callers.

**First step.** The read-only check, shown on the address step, with the cart still allowed to proceed (a warning, not a wall) until Ali decides whether out-of-range orders should be blockable at all.
