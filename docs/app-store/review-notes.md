# App Review Information

App Store Connect → your app version → **App Review Information**. Nothing here
is visible to customers, and it can be edited at any time.

## The fields

| Field | Value |
| --- | --- |
| Contact: first and last name | `<PLACEHOLDER: review contact name>` |
| Contact: phone number | `<PLACEHOLDER: review contact phone, international format, with the + and country code>` |
| Contact: email | `<PLACEHOLDER: review contact email>` |
| Sign-in required | **No** (see below) |
| Demo account: user name | *leave empty* |
| Demo account: password | *leave empty* |
| Notes | the text in the next section |

**Why "Sign-in required" is No.** App Store Connect requires a demo account only
"if your app requires a login to use it". Marketak does not: the first screen
offers **Explore as guest**, and a guest can browse shops, open menus, search
and fill a basket without an account (5.1.1(v), `packages/auth` login screen,
`app/lib/features/customer/home_wiring.dart:196`). Ordering needs an account,
which the Notes explain, and a reviewer opens one with their own Apple ID.

**Why there is no demo account.** Sign-in is Google or Apple only, by Ali's
decision: no email and password sign-in exists and none is being added. There is
therefore no password to hand over, and inventing one is not possible. The
reviewer arrives as a brand-new customer, which is the real first-run experience.

## Notes for Review

The field takes up to 4000 bytes. The text below is `3913` bytes as written,
including the `<PLACEHOLDER>` lines, which must be replaced before submitting.

```
Marketak is a delivery app for one city: El Arish (Arish), North Sinai, Egypt.
It is the customer app and the rider app in one binary, and it is cash only: you
pay the rider at the door, or the branch when you collect. Nothing is charged in
the app.

GETTING IN
- You can use most of the app without an account: on the first screen tap
  "Explore as guest". A guest can browse shops, open menus, search and fill a
  basket. Ordering needs an account, so the basket asks you to sign in first.
- There is no email and password sign-in. Sign in with Apple (or Google) is the
  only way in, and your own Apple ID is the right account: it creates an ordinary
  customer account with no history.
- We cannot supply a demo account: there is no password to supply.

SERVICE AREA, ADDRESS, AND PLACING AN ORDER
- The service area is the city of El Arish. The map opens where your phone is,
  and says so when it has no point. Move the pin to a street in El Arish and
  confirm. A sample address inside the area: 12 El Salam St, building 14, El
  Arish, any 11-digit phone. The line needs one letter; the phone 7 to 15
  digits.
- Choose a shop shown as Open. Opening hours are El Arish time (EET, UTC+2). A
  closed shop cannot be ordered from.
- At checkout the app asks for your name and mobile number if missing; fill them
  in and the order goes through.
- Payment is cash only: no card entry, no wallet, no in-app purchase anywhere.
- Please note: an order you place is a real order and reaches a real shop in El
  Arish. You can cancel it from the order screen until the shop accepts it, or
  within the first five minutes. If you would rather not place a live order,
  everything up to the Place order button can be reviewed without one.
- The delivery fee, including a higher fee for a far address, is on screen before
  you order. No address is refused for being out of range.

THE RIDER SIDE (disclosed under 2.3.1 and 2.5.19)
The rider app is not a separate download and it is not hidden: it is this app,
behind a role. A rider signs in like a customer, and becomes a rider in one of
two ways: the operator approves that account in the dashboard, or the person
types an access code the operator made there. Only then does a "Rider mode" row
appear in Profile, and tapping it opens the rider side. Until then the same
place in Profile offers "Deliver with Marketak", which sends a request to the
operator and, on the same screen, takes an access code. A customer account never
sees the rider side itself. A rider can start and end a shift, go online and
offline inside it, see the orders waiting for a rider, take one, call or message
the shop and the customer, move the order through its steps, hand an order back
before pickup, see the cash to collect, and open his account, his finished
orders and his shift. No customer data is reachable from it beyond the orders
that rider is carrying.
To review the rider side: <PLACEHOLDER: the route, see review-notes.md>

WHAT THE APP DOES NOT DO
- No online payment, no wallet, no stored balance and nothing to top up.
- No ratings, reviews, comments or user-published content.
- No live rider map. Tracking is a list of status steps, and every change is a
  push notification.
- No in-app chat. The Call and WhatsApp buttons open the phone's own dialer and
  WhatsApp, outside the app.
- No advertising, no analytics, no tracking of any kind, and no ATT prompt.

CRASH REPORTS
Crash reports go to Firebase Crashlytics (Google) to find and fix faults.
They carry the stack trace, phone model, and OS and app versions, and no name,
phone, address or order text.

NOTIFICATIONS
The app explains in its own words what notifications are for before the system
prompt appears. The only push is an order status change.

ACCOUNT DELETION
Profile, then Delete account. It clears the name, email and phone number, removes
the push tokens, erases every saved address, and deletes the Apple or Google
sign-in, so it cannot be used to sign in again. Signing up again with the same
number opens a new account.

IPHONE AND IPAD
The app is universal: the same layout on iPhone and iPad, rotating with the
device.

CONTACT
<PLACEHOLDER: review contact name>, <PLACEHOLDER: review contact email>,
<PLACEHOLDER: review contact phone>
```

### Optional paragraph: over-the-air updates

Paste this only after `docs/ota-updates.md` and the Shorebird patch workflows are
narrowed to fixes. As the repo stands, the patch policy allows new screens and
business logic, so a sentence promising "fixes only" would be false.

```
UPDATES
The app uses Shorebird to deliver fixes to its Dart code without a store update.
No feature is added or changed this way.
```

## Why each paragraph is in the notes

| Paragraph | Guideline | Grounded in |
| --- | --- | --- |
| What the app is, one city, cash only | 2.3.1(a) features described with specificity | `README.md`, `docs/spec-v3.1.md`, `supabase/migrations/0010_settings.sql` (cash-only constraint on `orders.payment_method`) |
| Guest browsing | 5.1.1(v) usable without login | `Explore as guest` on the login screen; `home_wiring.dart:196` sends a guest to sign-in only from the basket |
| Sign-in with Apple only | 4.8, and 2.3.1 | `packages/auth/lib/src/data/supabase_auth_gateway.dart` (`_oauth(SocialProvider.apple)`), `login_screen.dart` |
| No demo account | App Review Information rules | no password sign-in exists to demo |
| Map opens on the address's point or the phone's own position, address line and phone rules | 2.1(a) reviewable | `packages/location/lib/src/presentation/pin_picker_view_model.dart` (`centre`: the address's own point, else the position the phone already knows, else no map), `supabase/migrations/0156_address_details.sql` (line needs a letter, phone 7–15 digits) |
| Shop must be Open | 2.1(a) | `place_order` raises `vendor_closed` (`supabase/migrations/0045_pickup.sql:123`), `vendor_is_open` (0034) |
| Profile gate at checkout | 2.1(a) | `place_order` raises `profile_incomplete`; `cart_en.arb` "Complete your details" |
| Real order, cancel until the shop accepts | 2.1(a), 2.3.1 | `cancel_order` (0363) refuses with `cancel_order:vendor_accepted` once every part carries a shop's own acceptance, and a system acceptance does not count; the cart (`freeCancelUntilAccepted`) and the tracking row (`cancelFreeUntilAccepted`, `cancelUnavailable`, and `cancelUnavailableOnItsWay` when a rider is carrying the food) say the same rule in both languages |
| No out-of-range refusal | 2.3.1 accuracy | `calc_delivery_fee` (0013) flags out-of-range and raises the fee, never errors; `place_order` has no distance guard |
| Rider side, role, how it is reached | **2.3.1(a)** and **2.5.19** | `packages/rider/lib/src/presentation/role_gate_view_model.dart` (a fresh sign-in always lands on the customer home; the profile row is the only way across), `app/lib/features/rider/rider_mode_row.dart` (the row exists only for an approved rider), `app/lib/features/rider/rider_request_row.dart` and `packages/rider/lib/src/presentation/rider_code_field.dart` (the request row and the access code, drawn only while the dashboard switch `rider_self_signup_enabled` is on), `supabase/migrations/0204_role_codes.sql` (a code grants rider and never admin) |
| No ratings, no live map, no chat, no ads, no tracking | 2.3.1 accuracy; 5.1.2(i) no ATT | `docs/spec-v3.1.md` non-goals; `GoogleService-Info.plist` analytics off; no IDFA in the app |
| Crash reports, no customer details | 5.1.1 privacy label consistency | `docs/crashlytics.md` (D1–D3); `app/lib/main.dart` release-only hooks |
| Account deletion, what it does | 5.1.1(v) | `supabase/migrations/0075_delete_my_account.sql`, `0173_delete_my_account_wipes_address.sql`, `0174_account_deletion_removes_login.sql` and the `delete-account` edge function (the login is deleted, not only the profile), policy section 11 |

## The rider route: what Ali has to decide

The reviewer cannot reach the rider side on their own. Two routes exist, and one
of them has to be chosen:

1. **A demo video (no coordination needed).** Record the rider side on a phone
   (sign-in, Rider mode row, order list, accept, steps, cash, statement) and put
   it at a URL. `<PLACEHOLDER: rider demo video URL>`. The notes then say the
   rider side is shown in the video, and that a live walkthrough can be arranged
   on request.
2. **Approving the reviewer's account as a rider.** The reviewer signs in with
   Apple, tells us the email, and the account is approved in the admin dashboard;
   the Rider mode row then appears. This needs someone watching for that email
   during review, and it means a stranger's account is granted rider access for a
   few days. If Ali wants this, the notes line becomes: "Sign in with Apple, then
   email <PLACEHOLDER: review contact email> with the address you used and we
   will approve rider access for that account."
3. **An access code.** The reviewer signs in, opens "Deliver with Marketak" in
   Profile and types a code we make for them in the dashboard. The account
   becomes a rider at once, so nobody has to watch for an email during review,
   and the code can be single use with an expiry and revoked afterwards. This is
   the route the request row and the code field were built for, and it keeps the
   feature disclosed rather than a review trick: the reviewer takes the same path
   a rider takes. The row and the code field are behind a dashboard switch
   (`rider_self_signup_enabled`), so it has to be on in the review build.

Route 1 is the one to use unless Ali says otherwise: it asks nothing of the
reviewer and nothing of Ali during review. Route 3 arrived with the access code
and asks less of everyone, and which route to use is still Ali's call.

### A third route the build now has, and what it changes here

There is a way into the rider side that neither route above describes, and it is
in the app today. A dashboard switch, `rider_self_signup_enabled`, shows a
"become a rider" row in the customer app (`0205`), and the screen it opens takes
an access code that grants the rider role to the signed-in account (`0204`, with
a use count and an expiry on each code). The switch is off by default, so no
build has shown that row yet, and with it off the app has nowhere to type a code.

What it means for this folder. The paragraph above, and the Notes text, say the
operator approves a rider account before the Rider mode row appears. That is no
longer the only way in: with the switch on and a code in hand, a reviewer could
take the same path as a rider, which is exactly what `0205`'s own comment says
the switch is for. Before submitting, either the switch stays off and the Notes
stay as they are, or it goes on and the Notes gain one line naming the code and
saying where it comes from. A reviewer who finds a rider door the Notes do not
mention is the wrong way to disclose it, and a Notes paragraph that says approval
is the only way in is false the moment the switch is on.

## What a fresh account can and cannot do from outside Egypt

Checked in the code, not assumed:

**It can.** A brand-new account created in Cairo, London or Cupertino can set an
address inside El Arish and place an order end to end, because nothing in the
flow is gated on where the phone is:

- The pin picker opens on the address's own point when the address has one, and
  otherwise on the position the phone already knows (`PinPickerViewModel.centre`,
  `pin_picker_view_model.dart`). With neither it draws an empty state instead of
  a guessed place, and the two buttons under it take over. The app names no city
  of its own, so a reviewer outside Egypt pans from where their phone is to a
  street in the service area and confirms; "Use my location" is offered but
  never required.
- `add_address` (0156) accepts any line of 1–200 characters containing a letter,
  and any phone of 7–15 digits once spaces, dashes and a plus are removed. No
  Egyptian number and no Egyptian address format is required.
- `place_order` (0045, latest 0165) checks: signed in, profile complete, not
  blocked, no outstanding rider debt, address exists and has a point, lines
  valid, item available, vendor active and open, vendor count, fulfilment mode,
  promo. **There is no service-area check, no distance check and no geo check
  anywhere in it.** `calc_delivery_fee` (0013) marks an out-of-range leg and
  raises the fee; it never raises an error. This is deliberate: the spec says no
  order is ever blocked for being out of range.

**The two things that can stop it**, both of which the notes tell the reviewer
about:

- **A closed shop.** `place_order` refuses with `vendor_closed` and the app shows
  the reason. Opening hours are El Arish time, so a review in the Egyptian
  evening works and an early-morning one may not.
- ~~**The map has to draw.**~~ Since 0175 (Ali, 15 Dec 2026) the address step no
  longer depends on the map: a typed address saves with no point, the screen
  says the rider will call on arrival, and in the seeded flat fee mode the fee is
  the same. The map is still the normal path and is drawn from tiles Marketak
  serves itself (`MapEndpoints.tilesUrl`, pmtiles), so a failure there costs the
  pin and nothing else. Worth one test from outside Egypt before submitting, for
  the pin rather than for the order.

**The consequence nobody has decided yet:** an order placed in review is a real
order, dispatched to a real shop in El Arish, with a rider going to a stranger's
address. The reviewer can cancel it from the order screen until the shop accepts
it, but a shop that accepts in seconds closes that door. `placeholders.md` carries
this as a decision for Ali: either a review-day arrangement on the admin live
board, or the notes tell the reviewer to stop at the Place order button (the
current text offers both, and the reviewer chooses).
