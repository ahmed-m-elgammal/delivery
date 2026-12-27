# English listing

App Store Connect → the version → **App Store** tab → English (U.S.) localization.
Character limits are App Store Connect's own: name 30, subtitle 30, keywords 100
**bytes**, promotional text 170, description 4000, What's New 4000.

## Name (30 characters)

```
Marketak: Grocery Delivery
```
26 characters. The brand first, then the two words people type when they want
this app. Apple indexes the name, so the words in it are not repeated in the
keyword field.

## Subtitle (30 characters)

```
Food and shops in El Arish
```
26 characters. Adds the two things the name cannot carry: that restaurants are in
it too, and where it works. El Arish is the service area named in the app's own
settings (`service_area_city` and `service_area_governorate`, migration 0054),
which is also the name checkout shows under the delivery address.

If the service area grows past El Arish, this subtitle and the Arabic one are the
first two fields to change; they are the only place a city is named.

## Keywords (100 bytes)

```
supermarket,restaurant,market,order,pickup,cash,North Sinai,near me,essentials,daily
```
84 bytes. No space after a comma: every space is a byte spent on nothing.

What is deliberately **not** in this list:

- `marketak`, `grocery`, `delivery`, `food`, `shops`, `El Arish` — all already
  indexed through the name and subtitle. Repeating them wastes bytes.
- `talabat`, `breadfast`, `uber eats`, `doordash` or any other app's name.
  Guideline 2.3.7 forbids packing metadata with other apps' names, and Apple
  removes them.
- `free`, `cheap`, `discount`, `offer`, `sale` — pricing words, 2.3.7.
- `medicine` — the app sells no medicine, and that has not changed: a
  pharmacy sells health products only (`docs/spec-v3.1.md`, non-goals). A
  keyword the app cannot serve is a rejection, not a ranking.
- `pharmacy` — the kind exists in the app from 26 Dec 2026, but no pharmacy is
  live in El Arish yet, so the word would promise a shop the app cannot open.
  It costs 9 bytes with its comma and fits beside the 84 above. Add it here on
  the day the first pharmacy opens; the field can be changed without a build.

## Promotional text (170 characters)

```
Now delivering in El Arish: restaurants, markets and supermarkets in one app. Pay cash at the door, follow every step of your order, and use it in Arabic or English.
```
165 characters. This field can be changed without a new build, so it is the one
to use for launch news later. It makes no claim the app does not meet: the city
is the configured service area, cash at the door is the only payment method, and
both languages ship in the bundle.

## Description (4000 characters)

```
The shops of El Arish, in one app.

Marketak brings the restaurants, markets, supermarkets and stores of El Arish to your door. Build a basket from one shop or from several, have it delivered or collect it from the branch yourself, and pay the rider in cash when it arrives. No card, no wallet, nothing to top up.

FIND WHAT YOU WANT
- The shops of the city in one list, each with its opening hours, its preparation time and its delivery fee before you commit to anything.
- Search by shop name or by product: type what you need and see which shop has it.
- Menus with photos, sizes and options, and items marked when they run out.
- Shops that deliver with their own riders are marked, so you know who is bringing it.

A BASKET THAT ADDS UP
- Build a basket from one shop, or from more than one shop in a single order.
- Apply a promo code at checkout.
- Add a note for the shop, and a note for the rider.
- Choose delivery to your door or pickup from the branch.
- The delivery fee is on screen before you order, and an address far from the shop is never refused: you see the higher fee first and decide.
- Pay cash on delivery, or cash at the branch when you collect. Nothing is charged inside the app.

FOLLOW EVERY STEP
- Placed, accepted, preparing, ready, picked up, on the way, delivered. Every step is a push notification, so you do not have to sit with the app open.
- Cancel from the order screen until the shop accepts, or within the first five minutes.
- Order again in a couple of taps.
- Keep the addresses you use, with the floor, the flat, a landmark and a note for the rider, and drop the pin on the map yourself.

BUILT FOR TWO LANGUAGES
Arabic and English, right to left and left to right, with the numbers written the way each language writes them.

LOOK AROUND WITHOUT AN ACCOUNT
Open the app and browse as a guest. Sign in with Apple or Google when you are ready to order.

FOR RIDERS
Riders use the same app. Sign in, and once the team has approved your account, Rider mode in your profile opens your side of it: the orders waiting for a rider, the steps of each delivery, the cash to collect at the door, and your statement and delivery history.

Marketak is a delivery service in El Arish, North Sinai, Egypt. Orders are paid in cash. Support is one tap away from every order, by call or on WhatsApp.
```
2,326 characters, well inside the limit. Every claim is traceable:

| Claim | Where it comes from |
| --- | --- |
| Restaurants, markets, supermarkets, stores | `docs/spec-v3.1.md` vendor types; `catalog_en.arb` browse tiles |
| Opening hours, preparation time, delivery fee on the card | `catalog_en.arb` `vendorCardOpensAt`, `vendorCardEta`, `vendorCardFee` |
| Search by shop or product | `catalog_en.arb` `searchHint` "Search vendors or products"; dish search repository |
| Photos, sizes and options, sold-out items | item options (0163/0165), `is_available`, item photo migrations |
| Own-rider shops marked | `catalog_en.arb` `vendorCardOwnRiders`, `vendorFleetVendor` |
| More than one shop in one order | `multi_vendor_cart_enabled` default `true` (0010), cap 3 (`max_vendors_per_cart`) |
| Promo code at checkout | `packages/cart` promo field and `SupabasePromoRepository` |
| Note for the shop, note for the rider | `cart_en.arb` order note; `addressNoteLabel` |
| Delivery or pickup | `cart_en.arb` `fulfilmentPickup`, `pickupPointLabel` |
| Fee shown first, far address never refused | `calc_delivery_fee` (0013) flags and raises the fee, never errors |
| Cash on delivery or at the branch | `cashOnDelivery`, `cashAtBranch` |
| Seven status steps, each pushed | `0005_status.sql`; notifications trigger 0047 |
| Cancel until the shop accepts | `cancel_order` (0363) closes on a shop's acceptance; the cart and the tracking row say the same rule |
| Order again | `ReorderUseCase`, `onOrderAgain` in `home_wiring.dart` |
| Saved addresses with floor, flat, landmark, note, pin | `0156_address_details.sql`, pin picker |
| Arabic and English, RTL | `app/l10n.yaml`, `ar.lproj` / `en.lproj`, locale digits in `AppNumberFormat` |
| Guest browsing | `Explore as a guest`, `home_wiring.dart:196` |
| Rider mode and the rider side | `role_gate_view_model.dart`, `rider_mode_row.dart`, `rider_en.arb` |

What is **not** in the description, on purpose, because it is in the spec and not
in the app: scheduled orders (`tasks.md` 1.25 unchecked), items sold by weight
(`place_order` refuses with `weight_item_not_supported`), ratings and reviews,
a live rider map, and online payment.

## What's New in This Version

**Leave empty.** App Store Connect does not offer this field for a first version;
it appears from the first update onward.

For 1.1 and later, the same rules apply as everywhere else in this folder: name
what changed, no pricing words, nothing the build does not do. A template:

```
- Fixed: <what was wrong, in the user's words>
- Improved: <what is faster or clearer>
- New: <only features that are in this build>
```

## Support URL (required)

```
<PLACEHOLDER: support URL>
```

Required, and it must lead to real contact information: an email address, a phone
number and a legal address, per App Store Connect's own wording. A bare contact
form does not satisfy it. Whatever page is used must also be reachable from inside
the app's help path, or a reviewer will ask why the store links somewhere the app
does not.

## Marketing URL (optional)

```
<PLACEHOLDER: marketing URL, or leave empty>
```

Optional. If there is no site yet, leave it empty rather than pointing at a page
that does not exist: a dead URL in metadata is a 2.1(a) rejection.

## Notes on the ASO

- **Only the name, subtitle and keywords are searchable.** The description is not
  indexed for App Store search (it is used for web search results), so it is
  written for a person deciding whether to install, and the search words live in
  the three indexed fields.
- **The name carries the brand and one category term.** "Grocery Delivery" is what
  the app does, in the words customers use. It is not a claim about speed, price
  or coverage, all of which would be unverifiable under 2.3.7 and 2.3.1.
- **The subtitle carries the second category and the place.** El Arish is a small,
  high-intent search in Egypt with almost no competition, and it is true.
- **Nothing is claimed about price.** No pricing word appears in any field, which
  is also why the in-app cancel line is kept out of every screenshot
  (`screenshots.md`).
- **Revisit the keywords with the first update.** Keyword edits ship with a
  version, so collect what customers actually search for in the first month and
  change them then, not now.
