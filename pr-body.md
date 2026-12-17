## What this is

The customer checkout rebuilt to Ali's reference (17 Dec), adapted to Marketak's crimson palette and type, with the money path rebuilt to match: the screen draws only what the server priced.

Draft on purpose: it needs the reviewer's read and CI green on this head before anything merges.

## The screen

- **Order summary**: title carries the item count ("Order Summary (2 items)"), a small info button opens the line items in a sheet with the quantity steppers (editing a quantity did not get lost when the rows moved behind the tap), items/delivery/discount rows, and the total as the loudest number on the card.
- **Promo**: its own card with title, hint and Apply; Apply opens the field in place. A code that fails keeps the field open with the reason, so a code picked on the home page cannot fail silently.
- **Special request**: one tappable row that opens the note sheet and shows the saved words back.
- **Payment**: a section title and the one method v1 has, cash on delivery, selected. No second row, no radio, no "coming soon".
- **Free cancel**: a pill with the dashboard's own minutes and "or until the vendor accepts", drawn only when the setting could be read.
- **Help**: Call and WhatsApp to the shop's own branch number; WhatsApp only when the number is an Egyptian mobile; nothing at all on a cart from two shops.
- **Place order**: one sticky button carrying the server's total, disabled with the reason whenever there is no total.

Left out of the reference deliberately: the cartoon header art, the "online payment coming soon" row (Apple rejects an incomplete feature, and a method that does not work simply does not appear), and the "cash only" line that repeated what the single method already said.

## Money

One `quote_cart` call prices the order: `items_total`, `delivery_fee`, `total` and each line's price. Nothing is added up in Dart. The displayed total is `quote.total - discount_total`, one subtraction of two server numbers; `place_order` remains the final authority.

**The fallback is gone.** `cart_quote_reader.dart` used to fall back to the vendor card's `from_fee` when the quote failed, which is only the whole fee in flat mode. A failed quote now leaves no total, says why, offers a retry, and keeps Place order disabled. A build with no quote source prices nothing and places nothing.

The Dart quote model was widened to carry what the server already sends: each line's name (both languages), variant label, quantity and line total.

## Special request: one note on the order (migration 0232)

There was no order-level note: the request rode on the first line of each vendor part, so a two-vendor order put one sentence on two dishes and a one-line order hid it inside a line item. 0232 adds `orders.note` (500-character check) and `p_note` on `place_order`, validated before the first write, with the old five-argument signature dropped and re-granted so an older app build still places. Per-line notes keep working and are untouched.

**Known gap, declared rather than implied:** the note is readable by the vendor, rider and admin through RLS, but no dashboard renders it yet, so a shop that opens an order today still reads only line notes. That is the vendor order card and the admin order detail, with a test each, and it is **a second PR that lands before this reaches Ali's customers**. I am not shipping a note field that promises something no vendor screen shows.

## The four sides

- **Customer**: the rebuilt screen above.
- **Vendor**: sees the order as before; the order-level note arrives with the second PR (above). Until then nothing regresses: the per-line note is untouched.
- **Rider**: unaffected; the door note on an address and the per-line note are unchanged.
- **Admin**: sees the order row as before; the order note arrives with the second PR.
- **Money**: no new money path. The totals shown are the ones `place_order` charges, the promo discount is `price_cart_promo`'s number, and cash on delivery is the only method (`orders.payment_method` accepts `cash`). Nobody new pays, nobody new is paid.

## Refusals

Six `place_order` codes that fell to the generic line now have their own sentence in both languages: `profile_incomplete`, `invalid_fulfilment`, `invalid_lines`, `note_too_long`, `invalid_idempotency_key`, `pickup_one_vendor`.

## Tests and frames

- `packages/orders`: 190 tests pass. `packages/cart`: 154 + 44 pass (2 skipped, pre-existing).
- `flutter analyze` clean on cart lib/tests, orders lib and `app/lib`; `check_file_size.sh` and `check_hardcoded_strings.sh` pass.
- Goldens regenerated with Flutter 3.50.2 and looked at: phone and tablet, English and Arabic, the summary sheet, the note sheet, the failed-quote state and the refusal line.
- New behaviour tests: no total without a quote, no placement without one, a failed quote says so, the note rides on the order and never on a line, the help row's three cases, a promo picked before the price lands still applies, the line-items sheet follows the cart (two taps move the line and the total), the placed state shows the server's own total, the six refusal codes each say their sentence, the special request row redraws after saving.
- SQL: `supabase/tests/028_place_order.sql` names the 6-argument `place_order` in its privilege assertions and now covers `orders.note`: the guard runs before the first write (a refused note leaves no `order_requests` row), exactly 500 characters is accepted, the note is stored trimmed and is not copied onto a line, and a retry with the same key answers the order it already placed without rewriting the note. The local box has no Postgres server, so this suite is verified by CI's db job, not locally.

## Known gaps, kept out of this PR on purpose

- `quote_cart` prices carts that `place_order` would refuse (no vendor cap, no `vendor_is_open`, no mixed delivery modes). The client-side cap is the cheap half and belongs to the cart lane.
- No vendor grouping in the sheet, and no help row on a multi-vendor cart: both need a vendor per line in the quote, which is a money-path change and Ali's call in the multi-vendor lane.
- `place_order:vendor_busy` is still in the refusal map and the server no longer raises it; it costs nothing and is harmless, but it is dead.

## Release rules

- **The migration goes before the build.** 0232 must be applied before any app build that sends `p_note` reaches a phone, or checkout fails with function-not-found against the dropped 5-argument form.
- **Prove the schema cache.** Right after deploy, make one real `place_order` call and confirm it answers: PostgREST caches the function signature, and a cached 5-argument entry fails a 6-argument call even though the database has it.
- The note must be readable on the vendor card and the admin order detail (second PR) before the note field reaches customers. Ali's release condition now covers four surfaces: vendor, admin, rider and the customer's own order.

## Review notes

- Migration 0232 needs the database review before merge.
- The screen is a layout; every number, decision and refusal is the view model's (AGENTS.md rule 1).
- The `support` seam was removed from `CartScreen` (Ali's number no longer belongs at checkout) and `CheckoutPolicy` was added, read at start from `cancel_window_min`.
