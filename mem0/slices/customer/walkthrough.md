# Marketak: the customer's side, end to end

A numbered walkthrough of every step a customer's journey goes through in the app, what call it makes, and the rule that decides what happens next.

Grounded in the repository at `main`, commit `79efd659` (25 Dec 2026). Citations are `path:line` inside the repo; `supabase/migrations/NNNN_*.sql:NN` is a line in that migration, which is the current definition of the function it names unless a later migration redefines it (each entry names the latest one).

Numbers match the diagram (`marketak-customer-journey.svg`). The diagram is one portrait page with a lane per actor: customer, app, database, vendor, rider.

Three things this document says plainly because the code says them plainly:

- **There is no phone-number sign-in.** Sign-in is Google or Apple; the phone number is collected at the profile gate before the first order.
- **There is no minimum order.** No column, no setting, no check. The smallest order the server accepts is one line of quantity 1.
- **There is no order chat.** No table, no screen, no function. It is planned, not built.

## 0. Open the app and sign in

### 1. Tap the icon

**Who:** The customer, on their phone.

**What happens:** The app starts. Firebase comes up and Crashlytics starts collecting (release builds only), then main() checks for the two build-time values that point it at the backend.

**Call:** `main()` — app/lib/main.dart:104

**Rule:** With no backend values the app runs on fixtures; with both present it builds the live seams (app/lib/main.dart:104-134).

### 2. Wire every repository once

**Who:** The app, at startup.

**What happens:** The Supabase client is created and every seam the screens use is filled from it: orders, catalog, item pricing, dish search, the saved cart, promos, the support number, the reorder limits, the cancel-window policy, push.

**Call:** `SupabaseAuthBackend.connect(...)` — app/lib/main.dart:139

**Rule:** One composition root, so a route rebuild never re-creates the cart (app/lib/main.dart:139-205).

### 3. A session is stored?

**Who:** The app.

**What happens:** The splash screen waits for a destination. A stored session goes straight to the home; no session opens the login screen.

**Call:** `SplashScreen(destination: _start())` — app/lib/main.dart:347, 303

**Rule:** The stored session is read from Supabase auth at startup (app/lib/main.dart:144); _start() picks login or home from it (app/lib/main.dart:303-307).

### 4. Sign in with Google or Apple

**Who:** The customer.

**What happens:** Two buttons and a guest link. There is no phone-number sign-in and no password sign-in in the customer app.

**Call:** `LoginViewModel.signInWithGoogle() / signInWithApple()` — packages/auth/lib/src/presentation/login_view_model.dart:67-69

**Rule:** Google and Apple only, no email-and-password anywhere in app/ or packages/ (AGENTS.md rule 6; packages/auth/lib/src/presentation/login_screen.dart:188-200).

### 5. Native sheet, then a token

**Who:** The app and the identity provider.

**What happens:** On Android and iOS the Google picker returns an ID token that is exchanged with Supabase; Apple's own sheet does the same with a nonce. A provider switched off on the project is refused before any sheet opens.

**Call:** `SupabaseAuthBackend.launchOAuth() -> signInWithIdToken` — packages/auth/lib/src/data/supabase_auth_backend.dart:91-160

**Rule:** Android signs in through the picker only, no browser page (docs/google-sign-in.md; supabase_auth_backend.dart:91-101).

### 6. A user row appears

**Who:** The database, at sign-in.

**What happens:** A shell row is written to public.users for the new account, so the customer exists before they have a name, a phone or an address. Nothing the client can do marks a profile complete.

**Call:** `trigger on_auth_user_created -> create_user_shell()` — supabase/migrations/0039_profile.sql:24, 51-52

**Rule:** profile_complete is server-managed: a trigger refuses any client-driven change, and save_profile is its only writer (0039_profile.sql:102-107).

### 7. Or browse as a guest

**Who:** The customer.

**What happens:** A guest gets an anonymous session and can look at everything. Every way into the cart routes back to the login screen, so a guest never reaches checkout.

**Call:** `LoginViewModel.exploreAsGuest() -> signInAnonymously()` — packages/auth/lib/src/presentation/login_view_model.dart:71; supabase_auth_backend.dart:168

**Rule:** Guests browse freely; Orders and Profile show a sign-in prompt and every way into the cart routes to login first (app/lib/main.dart:284-285; AGENTS.md rule 6).

### 8. Role gate, then home

**Who:** The app.

**What happens:** One gate decides which home to draw: the rider home for an approved rider, the customer home for everyone else. Both go through the same sign-in.

**Call:** `afterSignIn(isGuest, fresh, _home, _settingsRepository, _login)` — app/lib/main.dart:300-301

**Rule:** Rider mode is off until an admin approves the account (AGENTS.md rule 6).

## 1. The address and the map

### 9. Home reads the vendors

**Who:** The app, on the home screen.

**What happens:** The home asks for every listed vendor's card and the vendor types, and builds the list and the browse tiles from them.

**Call:** `catalog_vendor_cards(null) + from('vendor_types')` — packages/catalog/lib/src/data/supabase_catalog_gateway.dart:43, 57

**Rule:** Only active vendors come back, through row level security (supabase_catalog_gateway.dart:5-7; packages/catalog/lib/src/data/supabase_catalog_repository.dart:21-33).

### 10. The header shows the address

**Who:** The app.

**What happens:** The saved addresses are read with their map point (lat/lon are generated columns), default first. The header shows the line; a missing address never fails the home.

**Call:** `from('addresses').select('id, label, line, phone, is_default, lat, lon')` — packages/orders/lib/src/data/supabase_orders_gateway.dart:42-52

**Rule:** A failed address read leaves the header as the home data left it (packages/catalog/lib/src/presentation/home_view_model.dart:212-219).

### 11. Pick or add an address

**Who:** The customer.

**What happens:** Tapping the header opens the saved addresses. On the address screen the customer drops a pin on the map or uses the current location, and the line can fill itself from the point.

**Call:** `HomeViewModel.changeAddress() / AddressViewModel.setPin(), useMyLocation()` — packages/catalog/lib/src/presentation/home_view_model.dart:184; packages/cart/lib/src/presentation/address_view_model.dart:187, 199

**Rule:** Autofill is off in every shipped lane: it runs only with --dart-define=ADDRESS_AUTOFILL=true (app/lib/features/customer/address_autofill.dart:12-16).

### 12. Save the address

**Who:** The app, on the customer's behalf.

**What happens:** The typed line, the phone a rider will dial, and the point if there is one. Empty fields are sent as null so the server stores one spelling of 'not given'.

**Call:** `add_address(p_line, p_phone, p_lat, p_lon, p_label, p_floor, p_apartment, p_landmark, p_note)` — packages/cart/lib/src/presentation/address_view_model.dart:257-268; packages/orders/lib/src/data/supabase_orders_gateway.dart:67

**Rule:** The address is required; the point is optional (supabase/migrations/0175_address_may_have_no_point.sql:1-30).

### 13. Point given?

**Who:** The database.

**What happens:** An address saved without a point is stored and marked by the absent point: the rider's card says there is no pin and to call on arrival. It still works in flat-fee mode.

**Call:** `add_address(...)  -- p_lat/p_lon may be null` — supabase/migrations/0175_address_may_have_no_point.sql

**Rule:** In per-distance mode, or once delivery_range_km is set, place_order refuses it with place_order:address_no_location (0175; 0232_order_level_note.sql:211-214).

### 14. The map measures from that point

**Who:** The app.

**What happens:** The map view is the same vendor set, measured from the customer's default address point. No point means no distance rather than a distance from zero.

**Call:** `fetchVendorsForMap(nearLat, nearLon)` — packages/catalog/lib/src/data/supabase_catalog_repository.dart:36-46; packages/catalog/lib/src/presentation/home_view_model.dart:44, 130

**Rule:** Half a point is not a point: both coordinates or neither (supabase_catalog_gateway.dart:46-51).

## 2. Browse vendors and menus

### 15. Each card says open, busy, from-fee

**Who:** The database.

**What happens:** One call returns the card: name, logo, delivery mode, is_open, is_busy, next opening, prep time, the 'from' fee, order counts, whether the shop is new.

**Call:** `catalog_vendor_cards(p_vendor_id, p_near_lat, p_near_lon)` — supabase/migrations/0034_catalog_vendor_cards.sql:55-66

**Rule:** The fee shown is the base delivery fee, not a distance price, until an address is known (0034_catalog_vendor_cards.sql:1-10; base_delivery_fee 2500 piasters, 0010_settings.sql:57).

### 16. Open now?

**Who:** The database, in Cairo time.

**What happens:** A branch is open when now falls inside one of today's hour rows, or inside the past-midnight tail of yesterday's, and no closure covers it. A vendor is open when any active branch is open.

**Call:** `vendor_is_open(vendor_id, now())` — supabase/migrations/0034_catalog_vendor_cards.sql:23-44

**Rule:** One definition, read by the card and by place_order, so the two cannot drift (0034:23-44; 0232_order_level_note.sql:161).

### 17. Busy?

**Who:** The database.

**What happens:** A busy shop is still open: the card shows the pause (Arabic: مشغول) and no new order is taken. The pause carries an end time, so a closed laptop does not leave a shop stuck busy.

**Call:** `vendor_is_busy(vendor_id, now())` — supabase/migrations/0057_vendor_busy.sql:35-43

**Rule:** Busy is not closed (Ali, 52401086; 0057_vendor_busy.sql:1-20).

### 18. Open the vendor

**Who:** The customer.

**What happens:** The card comes first (an unlisted vendor fails there), then the categories, items and hours are read together, so a cold open pays for the slowest read rather than the sum.

**Call:** `catalog_vendor_cards(vendor_id) + vendor_menu(vendor_id) + vendor_page_hours(vendor_id)` — packages/catalog/lib/src/data/supabase_catalog_repository.dart:49-60

**Rule:** The page and the order must name the same branch: the oldest active one, the branch place_order picks (packages/catalog/lib/src/data/supabase_catalog_gateway.dart:79-87).

### 19. Menu, sizes and choices

**Who:** The app.

**What happens:** Every item with its variants (sizes and prices), its option groups, each option's price and the per-variant override. Nothing is priced by the app.

**Call:** `from('items').select(itemColumns)` — packages/catalog/lib/src/data/supabase_catalog_gateway.dart:20-26, 67-78

**Rule:** Row level security limits options to a live vendor's items (supabase_catalog_gateway.dart:8-13).

### 20. Sold out is live at once

**Who:** The vendor's dashboard (see the vendor slice).

**What happens:** The in-stock switch is one of the two vendor changes that go live without admin approval, so a sold-out dish disappears for customers immediately.

**Call:** `set_item_availability(item_id, available)` — supabase/migrations/0052_vendor_menu.sql:66-80

**Rule:** Only the picture and the sold-out switch are live; every other menu change waits for approval (AGENTS.md rule 6; 0052_vendor_menu.sql:1-20).

### 21. Search for a dish

**Who:** The customer.

**What happens:** Typing searches dishes across vendors, with an 'open only' filter. The search debounces and drops an answer that arrives after a newer one.

**Call:** `search_dishes(query, open_only)` — supabase/migrations/0078_search_dishes.sql:19; packages/catalog/lib/src/data/supabase_dish_search_repository.dart:18

**Rule:** The screen re-asks on every keystroke burst but keeps only the newest answer (packages/catalog/lib/src/presentation/search_view_model.dart:85-116).

### 22. The item page asks what it costs

**Who:** The app, on every choice and every quantity change.

**What happens:** The price on the page is the server's for exactly the choices selected. A required group with no answer keeps Add to cart closed.

**Call:** `price_item_line(p_variant_id, p_option_ids, p_quantity)` — packages/catalog/lib/src/data/supabase_item_pricing.dart:20; packages/catalog/lib/src/presentation/item_view_model.dart:200

**Rule:** A figure that does not match the current selection is never shown as this line's price and never reaches the cart (item_view_model.dart:85-100, 136-141).

## 3. The cart

### 23. Add to cart

**Who:** The customer.

**What happens:** The line is keyed by variant plus the chosen options, so the same dish with different choices is a different line; adding again adds to the quantity.

**Call:** `cartRepository.addItem(vendor, product, options, unitPricePiasters, quantity)` — packages/catalog/lib/src/presentation/item_view_model.dart:173-186

**Rule:** The price stored is for display only: checkout prices the order again (item_view_model.dart:171-174; packages/catalog/lib/src/data/in_memory_cart_repository.dart:55-90).

### 24. The cart lives on the phone

**Who:** The app.

**What happens:** Only the vendor, the variant, the quantity and the chosen option ids are saved. Names and prices are never trusted from the device.

**Call:** `PrefsCartStore.write()  -- key 'cart_lines'` — packages/catalog/lib/src/data/persistent_cart_repository.dart:56-70

**Rule:** A full disk must not break adding to the cart (persistent_cart_repository.dart:206-221).

### 25. Next launch: still on the menu?

**Who:** The app, at startup.

**What happens:** Each vendor's live menu is read again. A vendor that cannot be read, an item that is gone or sold out, or a choice the vendor removed drops that line.

**Call:** `PersistentCartRepository.restore(catalog)` — packages/catalog/lib/src/data/persistent_cart_repository.dart:126-175; app/lib/main.dart:165

**Rule:** Never throws: a bad store or an offline start gives an empty cart (persistent_cart_repository.dart:120-125).

### 26. The cart asks for a price

**Who:** The app, on open and after every change.

**What happens:** Every number the cart shows comes from this one call: items total, delivery fee, total, and each line's price as the server resolved it.

**Call:** `quote_cart(p_address_id, p_lines, p_fulfilment)` — packages/cart/lib/src/presentation/cart_quote_reader.dart:147; packages/orders/lib/src/data/supabase_orders_gateway.dart:102

**Rule:** Same resolution place_order uses, so the cart and the order cannot disagree (supabase/migrations/0167_quote_cart_lines.sql:1-12).

### 27. Quote answered?

**Who:** The database.

**What happens:** A quote that fails leaves the cart with no total at all. There is no fallback number, and Place order stays disabled until an answer lands.

**Call:** `quote_cart  -- refusals: no_address, no_location, options_invalid, option_unavailable` — supabase/migrations/0167_quote_cart_lines.sql:13, 100-140

**Rule:** A refused cart must never show a number the customer would not be charged (cart_quote_reader.dart:5-12, 184-190; cart_placer.dart:90).

### 28. A burst of taps costs one call

**Who:** The app.

**What happens:** While a quote is on the wire only the last request is kept, and a slow answer for an older cart is discarded rather than written onto the newer one.

**Call:** `CartQuoteReader.read()  -- one in flight, last one queued` — packages/cart/lib/src/presentation/cart_quote_reader.dart:86-118

**Rule:** A newer read wins (cart_quote_reader.dart:77-102).

## 4. Checkout

### 29. Open checkout

**Who:** The customer.

**What happens:** Checkout opens with the address book loading, a quote for the cart as it stands, and the cancel window the backend advertises.

**Call:** `CartViewModel(...)  -- quote, promo, address, note` — packages/cart/lib/src/presentation/cart_view_model.dart:24-65

**Rule:** The address the order will go to is quoted, never the default behind the customer's back (cart_view_model.dart:143-147).

### 30. Delivery or pickup

**Who:** The customer.

**What happens:** Pickup is offered only for a single-vendor cart whose vendor has a branch. Choosing it re-prices the cart: a pickup order has no delivery fee.

**Call:** `setFulfilment(Fulfilment.pickup)` — packages/cart/lib/src/presentation/cart_view_model.dart:177-185

**Rule:** Pickup is single-vendor while pickup_multi_vendor_enabled is off (0010_settings.sql:76; 0232_order_level_note.sql:186-189).

### 31. A scheduled time? Not built

**Who:** Nobody: the feature is not there.

**What happens:** Checkout offers ASAP only. orders.scheduled_for is never written, place_order sets release_at = now() with a comment saying scheduled orders are not built, and the four scheduled_* settings are seeded and read by no code at all.

**Call:** `(nothing)  -- release_at = now()` — 0232_order_level_note.sql:294-296; docs/open-items.md

**Rule:** The settings sit on the admin screen and nothing reads them (0010_settings.sql:71-74; docs/open-items.md). A scheduled order is a wish, not a branch the code can take.

### 32. Profile not ready?

**Who:** The app, on the customer's first order.

**What happens:** A first order needs a name, a phone and an address. profile_status says what is missing; the gate saves the profile first and then the address, and both calls are safe to repeat, so a failure halfway leaves the saved half saved.

**Call:** `profile_status() -> save_profile(name, phone) + add_address(...)` — packages/cart/lib/src/presentation/profile_gate_view_model.dart:96-190; 0039_profile.sql:72, 122

**Rule:** A guest has no users row at all and place_order refuses with profile_incomplete; the phone saved here is the number a rider dials (0039_profile.sql:1-20; 0232_order_level_note.sql:88-92).

### 33. Cash on delivery, the only method

**Who:** The customer sees it, the app draws it.

**What happens:** One row, already selected: cash on delivery, or cash at the branch for a pickup. There is no second method and no 'coming soon'.

**Call:** `PaymentMethodSection(pickup)` — packages/cart/lib/src/presentation/widgets/payment_method_section.dart:10-14

**Rule:** Cash on delivery only, no online payment code in v1 (AGENTS.md rule 6).

### 34. A note for the whole order

**Who:** The customer.

**What happens:** One free-text request rides on the order, not on a line. Over 500 characters is refused with place_order:note_too_long before anything is written.

**Call:** `setNote(note) -> p_note` — packages/cart/lib/src/presentation/cart_view_model.dart:260-263; 0232_order_level_note.sql:57-64

**Rule:** orders.note is the order's; per-item notes exist as a column nothing sends (supabase/migrations/0232_order_level_note.sql:1-10).

### 35. A promo code is priced by the server

**Who:** The customer, the database prices it.

**What happens:** The cart shows the backend's own discount for the code, priced against the current delivery fee. A fee that moves re-prices the code.

**Call:** `price_cart_promo(code, items, delivery_fee, vendor_discount)` — packages/promo/lib/src/data/supabase_promo_repository.dart:24; supabase/migrations/0044_promo_price_for_cart.sql

**Rule:** One engine, so the cart and place_order cannot disagree about what a code is worth (0044; cart_quote_reader.dart:37-42).

### 36. The delivery fee

**Who:** The database.

**What happens:** Flat mode: the base fee (2500 piasters = 25 EGP) for the first vendor, plus 25% of the base for each extra vendor. Per-distance mode: base plus per-km on the straight-line distance times 1.3, never below the base. Out-of-range adds a per-km charge and never blocks the order.

**Call:** `calc_delivery_fee(legs)` — supabase/migrations/0013_fee_engine.sql:26-95

**Rule:** Every number is a dashboard setting: base_delivery_fee, per_km_rate, extra_vendor_fee_pct, distance_factor, delivery_range_km (0010_settings.sql:52-64).

### 37. Minimum order?

**Who:** Nobody: the rule is not there.

**What happens:** There is no minimum order value anywhere: no column, no setting, no check. The smallest order the server accepts is one line of quantity 1, up to 100 of the same line and 200 lines.

**Call:** `(nothing)  -- no minimum exists in the code` — supabase/migrations/0010_settings.sql:44-78; 0232_order_level_note.sql:117-127

**Rule:** The only quantities in place_order are technical guards, not a business minimum (0232_order_level_note.sql:117-140). This is worth telling Ali plainly: if he wants a minimum, it does not exist yet.

### 38. The Place order guards

**Who:** The app.

**What happens:** Place order does nothing while a placement is in flight, while the menu is being re-read, while a quote is on the wire, when the cart is empty, or when there is no total.

**Call:** `CheckoutPlacement.checkout(...)` — packages/cart/lib/src/presentation/cart_placer.dart:77-95

**Rule:** A cart is never sent twice and never sent without a total the server agreed to (cart_placer.dart:86-92).

## 5. What the database decides when the order is placed

### 39. Send the order

**Who:** The app, as the signed-in customer.

**What happens:** One call carries the address, the lines (variant, quantity, options, never a price), the code, the fulfilment, a fresh idempotency key per attempt and the note.

**Call:** `place_order(p_address_id, p_lines, p_promo_code, p_fulfilment, p_idempotency_key, p_note)` — packages/orders/lib/src/data/supabase_orders_gateway.dart:125-139; packages/cart/lib/src/presentation/cart_placer.dart:99-118

**Rule:** Lines carry no price: every number is computed by the function (0232_order_level_note.sql:5-10).

### 40. Is this a retry?

**Who:** The database.

**What happens:** A key already used answers with the order it already placed, before any other check and before any write. Two simultaneous taps: one inserts, the other blocks and then returns the winner's order.

**Call:** `insert into order_requests ... on conflict do nothing` — supabase/migrations/0232_order_level_note.sql:66-86

**Rule:** The insert is the decision, not a read-then-write (0232_order_level_note.sql:66-73).

### 41. Who is asking?

**Who:** The database.

**What happens:** Signed in, a complete profile, not blocked, and no customer debt left from a refusal. Each failure is its own code, and the app has its own Arabic line for each.

**Call:** `place_order  -- not_signed_in / profile_incomplete / blocked / outstanding_debt` — supabase/migrations/0232_order_level_note.sql:55-99

**Rule:** Debt blocks the next order until it is settled (0232:96-99; docs/open-items.md, nothing in the console clears it).

### 42. Is every line buyable?

**Who:** The database.

**What happens:** The lines are resolved once, and every read below uses that one snapshot. The customer's own choices are judged before the dish: a selection the item does not sell is a different refusal from a dish that ran out.

**Call:** `place_order_lines(p_lines) -> item_not_found / options_invalid / option_unavailable / weight_item_not_supported / vendor_unavailable / vendor_closed / item_unavailable` — supabase/migrations/0232_order_level_note.sql:129-168

**Rule:** An order total and its parts cannot disagree even if a price changes mid-call (0232:129-133).

### 43. How many vendors?

**Who:** The database.

**What happens:** More than one vendor is allowed only while multi_vendor_cart_enabled is on, and never past max_vendors_per_cart (3). Pickup is one vendor. A cart mixing platform riders and an own-rider shop is refused.

**Call:** `too_many_vendors / pickup_one_vendor / mixed_delivery_modes` — supabase/migrations/0232_order_level_note.sql:176-193

**Rule:** Settings: multi_vendor_cart_enabled and max_vendors_per_cart (0010_settings.sql:51-52; 0160_multi_vendor_cart_on.sql).

### 44. Is the shop taking orders?

**Who:** The database, as each part is written.

**What happens:** A paused shop refuses the part, and the whole order with it. It is a trigger rather than a second copy of place_order, so every path that creates a part passes through it.

**Call:** `trigger order_parts_busy_guard -> place_order:vendor_busy` — supabase/migrations/0057_vendor_busy.sql:99-111

**Rule:** Busy is refused, closed is refused, and both are refused for pickup too (0057_vendor_busy.sql:1-20).

### 45. Distance, when it matters

**Who:** The database.

**What happens:** Distance is read only when a setting makes it matter (per-distance mode or a delivery range). A flat-fee shop never reads it. One leg per vendor, in cart order.

**Call:** `st_distance(branch.location, address.location) / 1000.0` — supabase/migrations/0232_order_level_note.sql:196-232

**Rule:** The branch used is the vendor's oldest active one, not the nearest: a known limitation while every vendor has one branch (0232:203-206).

### 46. The order row

**Who:** The database.

**What happens:** One row with the items total, the fee, the total payable, the settings the order was priced under, and the order-level note. Status starts at 'placed'.

**Call:** `insert into orders (items_total, delivery_fee_total, total_payable, fee_formula, settings_snapshot, derived_status, needs_confirmation_call, note)` — supabase/migrations/0232_order_level_note.sql:235-263

**Rule:** needs_confirmation_call is set from the customer's flag: a flagged customer's order waits for a confirmation call (0232:258-260).

### 47. One part per vendor

**Who:** The database.

**What happens:** Each vendor gets its own part with its own status, flow (delivery_platform, delivery_own_rider or pickup), prep time from the branch, and the cancel deadline now + cancel_window_min.

**Call:** `insert into order_parts (flow_code, status_code, items_total, delivery_fee_step, prep_time_min, release_at, cancellable_until, needs_preparation)` — supabase/migrations/0232_order_level_note.sql:265-301

**Rule:** Scheduled orders are not built: release_at is always now() (0232:294-296; docs/open-items.md).

### 48. Events, and the auto-accept

**Who:** The database.

**What happens:** Every status change is an append-only event. A part holding nothing that needs preparing is accepted by the system at placement, so dispatch can start immediately; a held part is not.

**Call:** `insert into order_events ('placed'), then 'accepted' when nothing needs preparing` — supabase/migrations/0232_order_level_note.sql:313-325

**Rule:** needs_preparation per part from the same snapshot the prices came from; a missing item row counts as needing preparation (0232:170-176).

### 49. Is the code valid?

**Who:** The database.

**What happens:** A bad or already-used code rolls the whole order back: no order exists, and the cart drops the discount it was showing.

**Call:** `apply_promo_to_order(order_id, code)` — supabase/migrations/0232_order_level_note.sql:327-335

**Rule:** A bad code never places an order silently (0232:329-334; packages/cart/lib/src/presentation/cart_view_model.dart:311-319).

### 50. Held for a call?

**Who:** The database, then an admin on the phone.

**What happens:** A flagged customer's order is placed but held: no shop sees it and no rider can take it until an admin confirms the call. The release writes the acceptance a held order was denied.

**Call:** `orders.needs_confirmation_call -> order_parts.is_held -> admin_confirm_order(order_id, note)` — supabase/migrations/0198_admin_confirm_order.sql:1-60

**Rule:** 0198 is the only writer of call_confirmed_at; a held order could otherwise only be cancelled (0198_admin_confirm_order.sql:1-12).

### 51. Did the total move?

**Who:** The app, on the success screen.

**What happens:** The order stands at the server's total, never the one checkout showed: the server priced the live rows at the moment it wrote the order. When the two numbers differ, the success screen says so instead of quietly swapping the figure.

**Call:** `CartPlacedState(quotedTotalPiasters, totalPiasters)` — packages/cart/lib/src/presentation/widgets/cart_placed_state.dart:53-63

**Rule:** The server's number is the amount the customer hands over; the quote is named only as a warning (cart_placed_state.dart:53-58; Arabic line cart_localizations_ar.dart:87).

## 6. The vendor

### 52. The shop is told

**Who:** The database.

**What happens:** A notifications row of type vendor_new_order goes to the shop's staff; the same dispatcher that sends customer pushes delivers it.

**Call:** `trigger order_parts_vendor_notification -> enqueue_vendor_order_notification()` — supabase/migrations/0280_vendor_new_order_notification.sql:40-78

**Rule:** A held part is not announced (0280:60-62).

### 53. Nobody answers?

**Who:** The database, on a schedule.

**What happens:** A part still unaccepted after vendor_alert_min (2 minutes) raises an alert for Marketak, repeating every vendor_alert_repeat_min until the shop acts. The alert closes itself when the part is accepted or leaves the waiting state.

**Call:** `sweep_vendor_alerts()  -- pg_cron, every minute` — 0056_vendor_alert_sweeper.sql:10-50; 0062_vendor_alert_cron.sql:1-16

**Rule:** The customer is not blocked: the order sits at 'placed', the cancel window still runs, and the alert is the platform's (0056:1-10; 0010_settings.sql:66-67).

### 54. Accept, with prep minutes

**Who:** The shop, on the vendor dashboard.

**What happens:** Accept writes two events in one call, accepted then preparing, and can set the prep time (1 to 240 minutes). The part moves to preparing.

**Call:** `vendor_order_action(part_id, 'accept', prep_min)` — supabase/migrations/0315_a_shop_can_confirm_its_own_orders.sql:206-222

**Rule:** One way a vendor-side step is written: vendor_order_action guards, then order_part_advance acts (0315:65-197, 203-222).

### 55. Or the shop confirms itself

**Who:** The database, at commit.

**What happens:** For a shop with vendors.auto_confirm on, the part is accepted and marked ready the moment the order commits, through the same path a human tap uses. Off for every shop until an admin turns it on.

**Call:** `trigger order_parts_auto_confirm -> auto_confirm_part()` — supabase/migrations/0315_a_shop_can_confirm_its_own_orders.sql:236-298

**Rule:** A held part, a pickup part and a part that needs preparing are not touched by the automatic path (0315:36-42).

### 56. Ready for the rider

**Who:** The shop.

**What happens:** Ready puts the bag in the rider pool. A pickup part becomes ready_for_pickup instead. A bag that becomes ready on an order a rider already carries goes to that rider.

**Call:** `vendor_order_action(part_id, 'ready')` — supabase/migrations/0315_a_shop_can_confirm_its_own_orders.sql:152-191

**Rule:** The second-bag join is the same code path for a tap and for the automatic confirmation (0315:158-191).

### 57. Or reject it

**Who:** The shop.

**What happens:** A rejection is allowed from placed, accepted, preparing or ready, and not once a rider is on any bag of the order. The part ends at 'rejected', which is terminal, and the customer sees اترفض.

**Call:** `vendor_order_action(part_id, 'reject')` — supabase/migrations/0315_a_shop_can_confirm_its_own_orders.sql:103-117

**Rule:** A shop may reject a part the system accepted for it, up to the moment a rider is assigned (0315:98-117).

## 7. The rider

### 58. A bag waits for a rider

**Who:** The database.

**What happens:** A delivery part on platform riders is offered when it is ready with a rider-less bag, or accepted with nothing to prepare. A held part is never offered; a bag somebody already delivered does not hold the order against others.

**Call:** `part_waiting_for_rider(fulfilment, delivery_mode, status_code, rider_id, is_held, needs_preparation)` — supabase/migrations/0132_delivered_bag_does_not_hold_the_order.sql:15-66; 0129_stuck_no_prep_claimed_is_a_rider_wait.sql:44-60

**Rule:** The pool and the board read the same predicate, so they cannot disagree (0132:15-66).

### 59. The pool lists orders

**Who:** A rider, online.

**What happens:** Every online platform rider sees the orders with a bag waiting, nearest branch first, with the cash to collect at the door and the distance. No customer name, phone or address on the card.

**Call:** `rider_pool()` — supabase/migrations/0132_delivered_bag_does_not_hold_the_order.sql:15-66

**Rule:** One order goes to one rider: the pool lists orders, not bags (0109_rider_claim_pool.sql:1-30).

### 60. Claim the order

**Who:** The rider.

**What happens:** One conditional update over every waiting part of the order. The loser of a simultaneous claim blocks, re-checks, and gets already_taken. The cap on active claims is checked under a per-rider lock.

**Call:** `rider_claim(order_id)` — supabase/migrations/0132_delivered_bag_does_not_hold_the_order.sql:68-160

**Rule:** An unknown order id answers already_taken, so ids cannot be probed (0109_rider_claim_pool.sql:25-30).

### 61. Picked up, on the way, delivered

**Who:** The rider.

**What happens:** Each step is an event with a role the step allows. 'delivered' is terminal and writes the money: the rider's earning, the shop's due, the cash in hand.

**Call:** `order_events ('picked_up', 'on_the_way', 'delivered') with actor_role 'rider'` — supabase/migrations/0005_status.sql:29-54

**Rule:** Status is data, not code: the steps and who may set them live in status_steps (AGENTS.md rule 6; 0005_status.sql:29-54).

## 8. What the customer sees afterwards

### 62. Tracking reads the order

**Who:** The app.

**What happens:** One read brings the order, its parts (with vendor names and item lines), its status events and the refusal outcome rows. Row level security limits it to the customer's own orders.

**Call:** `from('orders').select(_orderColumns)` — packages/orders/lib/src/data/supabase_orders_gateway.dart:165-206

**Rule:** The parts come back in a promised order, not in whatever order the server built them (supabase_orders_gateway.dart:186-190).

### 63. And then listens

**Who:** The app.

**What happens:** The tracking screen watches its own order row and its event rows, and re-reads when either changes. The subscription is cancelled when the screen closes.

**Call:** `client.channel('order:$orderId').onPostgresChanges(orders, order_events)` — packages/orders/lib/src/data/supabase_order_live_updates.dart:22-62

**Rule:** Realtime is used only on the active-order screen, to stay inside the free tier (AGENTS.md, backend rules; 0038).

### 64. The order status is derived

**Who:** The database.

**What happens:** Every event is validated: the step must belong to the part's flow, the role must be allowed to set it, and a terminal part cannot move. The order's own status is then the earliest step among the parts still moving.

**Call:** `apply_order_event() -> derive_order_status(order_id)` — supabase/migrations/0026_status_event_guards.sql:4-42, 45-88

**Rule:** Mixed outcomes: delivered if any part was delivered, cancelled only if every part ended cancelled (0026:30-34).

### 65. Steps on the screen

**Who:** The app.

**What happens:** The timeline is drawn from the config table, not from a list in the app: اتبعت، اتقبل، بيتحضّر، جاهز، الطيار استلمه، في الطريق، اتسلم.

**Call:** `from('status_steps').select(...).order('position')` — packages/orders/lib/src/data/supabase_orders_gateway.dart:208-215

**Rule:** Never hardcode the step list as an enum in the app, server or dashboards (AGENTS.md rule 6).

### 66. The estimate

**Who:** The database.

**What happens:** Preparation time plus travel time (distance times distance_factor over eta_speed_kmh), as 'about X min'. The slowest bag decides; anything unknown answers with nothing rather than zero.

**Call:** `order_estimate(order_id)` — supabase/migrations/0220_order_estimate.sql:96-200

**Rule:** An absent estimate beats an invented one; no routing service, so it is straight-line distance (0220_order_estimate.sql:15-40).

### 67. Every change pushes

**Who:** The database, then the push function.

**What happens:** A derived status change writes a notifications row carrying a text key, and a trigger asks the send-push function to deliver it. The app renders the localized text; no translated sentence is stored or sent.

**Call:** `trigger orders_status_notification -> dispatch_notification() -> send-push -> FCM` — supabase/migrations/0047_push_notifications.sql:50-110

**Rule:** No order status changes without a push, and a push exists only because a status changed (AGENTS.md rule 6; 0047:1-25).

### 68. A tap opens tracking

**Who:** The app.

**What happens:** A customer push opens the tracking screen. A rider push puts the app on the rider side and keeps the order for the rider home to open.

**Call:** `_openFromPush(PushMessage)` — app/lib/main.dart:239-250

**Rule:** A held bag opens nothing: the rider side hides it (app/lib/main.dart:245-247; 0314).

## 9. Cancel, refusals, history

### 69. Cancel while the window is open

**Who:** The customer.

**What happens:** The screen offers Cancel while the order is cancellable, judged against the clock, so the control closes by itself when the window ends. Cancelling writes a cancelled event on every moving part and marks the lines cancelled.

**Call:** `cancel_order(order_id, reason)` — packages/orders/lib/src/data/supabase_orders_gateway.dart:151; supabase/migrations/0313_a_cancel_cannot_take_a_bag_the_rider_holds.sql:45

**Rule:** The window is cancel_window_min (5) from placement, snapshotted on the part (0010_settings.sql:70; 0232:283-300).

### 70. Can it still be cancelled?

**Who:** The database.

**What happens:** Out of time once every moving part is accepted by the shop, or once the window has passed, or once a rider is carrying a bag. A system acceptance at placement does not close the window.

**Call:** `cancel_order  -- not_cancellable / vendor_accepted / past_pickup / window_closed` — supabase/migrations/0313_a_cancel_cannot_take_a_bag_the_rider_holds.sql:100-140

**Rule:** A cancel cannot take a bag a rider is already carrying; that case is a refusal, the door that already knows how to settle it (0313:1-40).

### 71. Refused at the door

**Who:** The database, written by an admin recording the refusal.

**What happens:** The customer sees the reason (صنف غلط، كان فيه صنف ناقص، الأكل كان تالف، بارد أو مش زي الوصف، متأخر عن الميعاد) and who bore each cost. Cash is not refunded by card: the outcome says what is owed and to whom.

**Call:** `part_outcomes(reason_code, fee_piasters, food_piasters, returnable_piasters, payer_fee, payer_food, payer_returnable)` — supabase/migrations/0212_refusal_codes_and_payers.sql:128-165

**Rule:** The customer reads the decision, never the admin's note (0212_refusal_codes_and_payers.sql:206-214).

### 72. Order again

**Who:** The customer.

**What happens:** A past order is re-read against the live menus and put back in the cart: prices are today's, a gone or sold-out item is left out, and the vendor limit is the dashboard's setting.

**Call:** `ReorderUseCase / reorder_use_case.dart` — packages/cart/lib/src/domain/reorder_use_case.dart:1-50

**Rule:** The customer is told which lines were left out and why: gone, sold out, or past the cart's vendor limit (reorder_use_case.dart:1-40).

### 73. The history list

**Who:** The app.

**What happens:** The last 20 orders with their parts, totals and outcomes, split into active and past. An empty list is its own designed screen, not a spinner.

**Call:** `from('orders').select(...).order('placed_at').limit(20)` — packages/orders/lib/src/data/supabase_orders_gateway.dart:180-192

**Rule:** RLS limits the read to the customer's own orders (supabase_orders_gateway.dart:14-16).

### 74. Order chat: not built

**Who:** Nobody yet.

**What happens:** There is no order chat in the product: no table in the database, no screen in the app, no function. Chat between customer and shop or rider is planned, not built.

**Call:** `(no table, no screen, no call)` — supabase/migrations/ (no chat table); docs/plan-mart-home-kitchen-and-chat-v2.md

**Rule:** The chat is part of the planned next updates, with messages deleted 48 hours after the order finishes (docs/plan-mart-home-kitchen-and-chat-v2.md; /memory knowledge/decisions/mart-and-home-kitchen-design.md).

## What the customer actually reads (the app's Arabic)

| code the server sends | what the customer sees | where |
| --- | --- | --- |
| `place_order:vendor_closed` | المحل قافل دلوقتي، فالطلب ما اتبعتش. جرّب تاني لما يفتح. | `cart_localizations_ar.dart:101` |
| `place_order:vendor_busy` | المحل مشغول دلوقتي، فالطلب ما اتبعتش. جرّب تاني بعد شوية. | `cart_localizations_ar.dart:97` |
| `place_order:vendor_unavailable` | المحل مش بياخد طلبات دلوقتي، فمافيش حاجة اتبعتت. | `cart_localizations_ar.dart:105` |
| `place_order:item_unavailable` | صنف من اللي اخترته مش متاح دلوقتي. حدّثنا السلة: بص على الأصناف واطلب تاني. | `cart_localizations_ar.dart:109` |
| `place_order:item_not_found` | صنف من اللي اخترته بقى مش موجود في المنيو. حدّثنا السلة: بص على الأصناف واطلب تاني. | `cart_localizations_ar.dart:113` |
| `place_order:option_unavailable` | في اختيار من اختيارات الصنف خلص. | `cart_localizations_ar.dart:417` |
| `place_order:options_invalid` | اختيارات الصنف اتغيرت. راجع الصنف وجرّب تاني. | `cart_localizations_ar.dart:413` |
| `place_order:address_no_location` | العنوان ده من غير نقطة على الخريطة، والتوصيل هنا محسوب بالمسافة. حدد نقطة على الخريطة وجرب تاني. | `cart_localizations_ar.dart:409` |
| `place_order:address_not_found` | العنوان اللي اخترته مش محفوظ خلاص. اختر عنوان تاني. | `cart_localizations_ar.dart:405` |
| `place_order:too_many_vendors` | السلة فيها محلات أكتر من اللي الطلب الواحد بياخدهم. اطلب من محل واحد في المرة. | `cart_localizations_ar.dart:129` |
| `place_order:mixed_delivery_modes` | السلة فيها محلات طريقة توصيلهم مختلفة. اطلب من محل واحد في المرة. | `cart_localizations_ar.dart:133` |
| `place_order:outstanding_debt` | عليك مبلغ متأخر، فالطلب ما اتبعتش. سدده مع الدعم وجرّب تاني. | `cart_localizations_ar.dart:121` |
| `place_order:blocked` | الحساب ده مش بيقدر يطلب دلوقتي. كلّم الدعم وإحنا نظبطها. | `cart_localizations_ar.dart:125` |
| `place_order:weight_item_not_supported` | الأصناف اللي بتتوزن لسه مش بتنفع تتطلب من التطبيق. شيل الصنف ده وجرّب تاني. | `cart_localizations_ar.dart:117` |
| `place_order:note_too_long` | الطلب الخاص طويل أوي. قصّره وجرب تاني. | `cart_localizations_ar.dart:491` |
| `(any other refusal)` | حصلت مشكلة وإحنا بنبعت طلبك. جرّب تاني. | `cart_localizations_ar.dart:94` |
| `total changed while ordering` | الإجمالي اتغيّر وانت بتطلب، فممكن يكون مختلف عن اللي شفته قبل كده. | `cart_localizations_ar.dart:87` |
| `step: placed` | اتبعت | `orders_localizations_ar.dart:166` |
| `step: accepted` | اتقبل | `orders_localizations_ar.dart:169` |
| `step: preparing` | بيتحضّر | `orders_localizations_ar.dart:172` |
| `step: ready` | جاهز | `orders_localizations_ar.dart:175` |
| `step: picked_up` | الطيار استلمه | `orders_localizations_ar.dart:184` |
| `step: on_the_way` | في الطريق | `orders_localizations_ar.dart:187` |
| `step: delivered` | اتسلم | `orders_localizations_ar.dart:190` |
| `step: cancelled` | اتلغى | `orders_localizations_ar.dart:245` |
| `step: rejected` | اترفض | `orders_localizations_ar.dart:248` |
| `vendor busy pill` | مشغول | `catalog_localizations_ar.dart:31` |
| `estimated time row` | الوقت المتوقع | `orders_localizations_ar.dart:163` |
| `payment row` | الدفع عند الاستلام | `orders_localizations_ar.dart:150` |

The app maps the server's code to this text (`packages/cart/lib/src/presentation/checkout_failure_text.dart:15-59`); it never prints the server's prose, and an unknown code falls back to the generic line (`cart_localizations_ar.dart:94`).
