# tasks.md (Marketak ماركتك)

The build is not a plan any more. `app/` and `packages/` hold 850 Dart files,
`supabase/migrations` holds 229 migrations, `supabase/tests` holds 164
SQL tests and the Dart packages hold 329 test files. This file says, per task,
what the code does now and where it does it. Product behavior comes from
`docs/spec-v3.1.md`, the rules from `docs/rules-v1.md`, and what is agreed but
still missing is in `docs/open-items.md`.

Every task keeps its number, because other documents and PRs point at the
numbers. The state words mean:

- **built** the code is in and a test or a migration pins it.
- **partly** something is in and something the task names is not; the line says
  which.
- **not built** nothing in the repo does it.

Rules for every change stay in `AGENTS.md` (MVVM plus modules, no hardcoded
strings or theme values, shared widgets, the 350 line cap).

## Milestone 0: Foundation

- [x] 0.1 Repo structure. **built.** `app/` (Flutter), `packages/` (15 feature
  and shared modules), `web/` (admin and vendor dashboards), `supabase/`
  (migrations, functions, tests), `workers/` (map tiles, menu photos, menu AI),
  `e2e/` (Playwright), `tools/`, `docs/`.
- [x] 0.2 Flutter project and module skeleton. **built.** Android
  `applicationId` and the iOS bundle id are both `com.jaylak.mobile`
  (`app/android/app/build.gradle.kts`, `app/ios/Runner.xcodeproj`). Modules:
  `auth`, `profile`, `location`, `catalog`, `cart`, `promo`, `orders`, `rider`,
  `notifications`, `help`, `settings`, plus `legal`, `core`, `shared_ui` and
  `test_harness`. `tools/check_module_deps.py` runs in CI.
- [ ] 0.3 State management and DI. **partly.** Every screen's state is a
  `ChangeNotifier` view model, and dependency wiring is one composition root
  (`app/lib/main.dart`), which is the pick in practice. There is no shared view
  model base class and no `docs/` note recording the choice, which is what the
  task asks for.
- [x] 0.4 Localization. **built.** 20 ARB files (one pair per package plus
  `app/lib/l10n`), generated localizations, RTL, and
  `tools/check_hardcoded_strings.sh` fails the build on a string literal in a
  widget (allowlist in `tools/string_gate_allowlist.txt`).
- [x] 0.5 Theme and design tokens. **built.** `packages/core/lib/src/theme`,
  `docs/design/tokens.json` generating the dashboard tokens, Cairo font in
  `app/assets/fonts`, light only.
- [x] 0.6 `shared_ui` starter set. **built.** 69 Dart files under
  `packages/shared_ui/lib`, including buttons, fields, cards, chips, the status
  pill, dialogs, sheets, empty/error/offline states, skeleton gates, the price
  label and the quantity stepper.
- [x] 0.7 CI. **built.** `ci.yml` runs the 350 line cap, the secrets check, the
  module dependency check, the hardcoded string and colour check, the settings
  read check, the status code check, and the database suite. Android builds have
  their own lanes (`android-aab.yml`, `android-apk.yml`). The iOS release lane is
  in the repo and switched off behind `IOS_RELEASE_ENABLED` until the Apple
  account, the App Store Connect key and the signing secrets exist.
- [ ] 0.8 Supabase staging and production projects. **partly.** The test project
  is `marketak-test` and the real one is `marketak`; `production-migrate.yml`
  applies to production, `.env.example` holds names only. The Cloudflare signup
  and card questions are still open in `docs/open-items.md`.
- [x] 0.9 Database schema v1. **built.** `0001` to `0011` and everything after
  them: one generic vendor entity, parts per vendor, status as data, money in
  integer piasters, append-only events.
- [x] 0.10 Row Level Security and its tests. **built.** `0017` and `0018`, with
  role behaviour covered by the SQL suite.
- [x] 0.11 Settings seeded, typed client. **built.** `0010` seeds every default,
  `0049` adds the admin screen's set, `packages/settings` reads them typed, and
  `tools/check_settings_read.py` fails CI on a key that nothing reads unless it
  is marked not live with a reason.
- [x] 0.12 Auth. **built.** Supabase Auth with Google and Apple (Apple through
  its own sheet and an id token, `packages/auth/lib/src/data`). Roles are rows
  in `user_roles`, and `0204` adds a role code a signed-in account can redeem for
  the rider role when nobody is free to approve it. No Firebase link: Firebase is
  push and crash reports only.
- [ ] 0.13 Firebase, FCM and Crashlytics. **partly.** Crashlytics and FCM are in
  the app (`app/lib/main.dart`, `packages/notifications`, `docs/crashlytics.md`).
  Sentry for the web dashboards is not installed.
- [x] 0.14 Nightly database backup to R2. **built.** `db-backup.yml` dumps the
  database, restores the dump into a scratch Postgres and counts what came back,
  so the run proves the file rather than the bytes; `db-backup-freshness.yml`
  fails when the last good dump is stale. Restoring into a real project is
  written down in `docs/production-go-live.md`.
- [x] 0.15 Map spike. **built.** Protomaps PMTiles served from R2 through
  `workers/map-tiles`, drawn by `packages/location`, with the bench and check
  lanes (`map-bench.yml`, `map-check.yml`) and the numbers in
  `docs/map-performance.md`.
- [x] 0.16 Fee engine. **built.** `0013`, with the spec's worked examples in the
  SQL suite.
- [x] 0.17 Notification service. **built.** `0047` writes one row per status
  change and `supabase/functions/send-push` sends the status code and the text
  key; the app renders the words.
- [ ] 0.18 Developer docs. **partly.** `README.md` covers running the database
  and the tests, and `AGENTS.md` covers the rules. There is no note on adding a
  module, a string or a common widget.
- [x] 0.19 Server-side promo validation and totals. **built.** `0014`, `0021`,
  `0029`, `0030`, `0044`.
- [x] 0.20 Fee rounding and integer piasters. **built.** `0013`.
- [x] 0.21 Cash ledger entries. **built.** `0015`, `0024`, `0060`, `0064`,
  `0105`.
- [x] 0.22 Refusal counting, the approval gate, customer debt. **built.** `0016`
  counts and flags, `0064` writes the debt, `0065` records a refusal from the
  admin side, `0201` and `0202` hold a flagged order and release it.
- [x] 0.23 Vendor missed-order alert. **built.** `0056` sweeps, `0062` runs it
  on cron, `vendor_alert_min` and `vendor_alert_repeat_min` are settings.
- [x] 0.24 Rider location endpoint. **built.** `0176` writes one row per rider in
  place at `rider_location_interval_s` (30 seconds), `0177` counts available
  riders for the board.
- [x] 0.25 Vendor branches. **built.** `0003`, `0042`, `0043`, `0163`.
- [x] 0.26 Weight items schema. **built** as schema (`0004`, `0076`). The
  ordering flow is not built; see 1.24.
- [ ] 0.27 Scheduled orders. **not built.** `orders.scheduled_for` exists and is
  never written, `place_order` writes `release_at = now()`, and the four
  `scheduled_*` settings have no reader. See 1.25.
- [ ] 0.28 Catalog import format. **partly.** Menu photos become data through
  `workers/menu-photos` and `workers/menu-ai`, and vendor edits go through the
  approval queue. The friend's JSON schemas are not the bulk import format yet.
- [x] 0.29 Pickup orders. **built** on the server. `0045` and `0046`: a pickup
  part has no rider, no dispatch, no delivery fee and no ledger entry, with its
  own flow (`placed`, `accepted`, `preparing`, `ready_for_pickup`, `collected`).
- [x] 0.30 Secrets handling. **built.** `.env.example` carries names only,
  `.gitignore` covers every `.env*`, and `tools/check_secrets.sh` fails CI.
- [x] 0.31 Tests for the business model. **built.** 152 SQL tests, 277 Dart test
  files, `order-e2e.yml` and `e2e/` for the full flows on the test project.
- [x] 0.32 Push notifications, app side. **built.** `packages/notifications`:
  permission handling, token registration (`0047`), foreground display, tap
  routing to the screen the push names, and the pre-permission sheet.
- [ ] 0.33 OTA updates. **partly.** `app/shorebird.yaml` and the release and
  patch lanes are in the repo. `shorebird init` has not run, no rehearsal release
  and patch has been proved on a phone, and the iOS lane waits on the Apple
  account.

- [x] 0.34 Split `packages/orders/lib/src/domain/order_tracking.dart`.
  **built.** The file was 564 lines and over the 350 line cap since it was
  written, and the gate never saw it until `tools/check_file_size.sh` escaped the
  glob dots (`*.g.dart` had been excluding every path ending in g<anything>dart).
  It is now three files behind the same API - `order_tracking.dart` (273, the
  order detail), `order_part_tracking.dart` (197, one part) and
  `order_tracking_steps.dart` (121, the step and refusal vocabulary), the last
  two re-exported by the first so no import changed - and the exception line in
  `tools/check_file_size.sh` is empty. `tools/test_check_file_size.sh` now fails
  if the escaping goes back to the unescaped form.

## Milestone 1: Customer app

The customer side is the customer home in `app/lib/features/customer`, the
screens in `packages/catalog`, `packages/cart`, `packages/orders`,
`packages/profile`, `packages/settings`, `packages/legal`, `packages/help`,
`packages/auth` and `packages/notifications`, and the server functions those
screens call.

- [ ] 1.1 Splash, language choice, onboarding. **partly.** The splash is built
  (`app/lib/features/splash`, Lottie accent, hands off to the login or the home).
  The language is switched from Settings, not chosen on first run, and there are
  no onboarding screens.
- [x] 1.2 Guest browsing. **built.** `Explore as a guest` on the login screen; a
  guest browses the home, a vendor page and search, and every cart entry routes
  them to sign-in first.
- [x] 1.3 Google and Apple sign-in. **built.** `packages/auth`, including Apple's
  own sheet and the id token exchange. No email and password sign-in exists in
  the app.
- [x] 1.4 Profile completion gate. **built.** `0039` and the gate at place time
  (`packages/cart/lib/src/presentation/profile_gate_screen.dart`): name, phone
  and an address. A map point is not required (`0175`).
- [x] 1.5 Location and saved addresses. **built.** The full-screen pin picker,
  the device position, saved addresses with floor, flat, landmark and a note
  (`0037`, `0156`, `0175`), and the server fee engine for distance.
- [x] 1.6 Home. **built.** Address header with the cart icon and its badge, a
  search bar, one hero card (live order, then the last order, then a promo), the
  promo carousel, a photo strip (Restaurants, the merged Market group, and
  available catalogue matches for Pizza, Crepes, Fattah or Starters), then
  Popular near you, New vendors and Open now. Closed vendors are
  dimmed with the time they open.
- [x] 1.7 Search. **built.** `0078` searches dishes and vendor names in Arabic
  and English, with an open-now switch and a two letter minimum. Before the
  customer types, categories from the loaded catalogue open matching vendors.
- [x] 1.8 Vendor page. **built.** Cover, name, open or busy pill, prep time, fee,
  call and WhatsApp buttons, address, opening hours, menu sections, the cart bar.
- [x] 1.9 Product list and details. **built**, and it now includes choices: item
  variants, option groups (single choice and multi), and add-on prices resolved
  by the server (`0164`, `0165`, `0168` to `0172`). The item page shows the
  server's price for the chosen line, never its own arithmetic.
- [x] 1.10 Cart. **built.** Quantity edit, a block per vendor, and more than one
  vendor in a cart: `multi_vendor_cart_enabled` is on and `max_vendors_per_cart`
  is 3 (`0160`, `0010`). A cart mixing a platform-rider vendor and an own-rider
  vendor is refused by `place_order`.
- [x] 1.11 Checkout. **built.** Address, the server's quoted fee for that
  address, the promo field, the cash row (or cash at the branch for pickup), an
  order note, delivery or pickup, and place order with an idempotency key
  (`0108`).
- [x] 1.12 Promo codes. **built.** `0014` prices percent, fixed and free
  delivery promos on the server; the cart shows the discount the server returns
  and re-prices the code when the fee or the cart moves.
- [x] 1.13 Order tracking. **built.** One card per vendor part, tabs when there
  is more than one, the timeline from `status_steps`, realtime on the active
  order (`0038`, `0081`), and a push per status change. The steps are data: the
  delivery flow is `placed`, `accepted`, `preparing`, `ready`, `picked_up`,
  `on_the_way`, `delivered` (`0005`).
- [x] 1.14 Cancel. **built.** Whole order only, within `cancel_window_min` (5) or
  until the vendor accepts, whichever comes first, and a system acceptance does
  not close the window (`0036`, `0107`, `0120`).
- [ ] 1.15 Item unavailable after the order. **not built.**
  `unavailable_item_cancel_min` has no reader, and `order_items.cancelled_at` is
  only ever set by a whole-order cancel.
- [ ] 1.16 Refused or undelivered order handling the customer can see. **partly.**
  The refusal debt is recorded and blocks the next order until it is settled, and
  the tracking screen shows a rejected or cancelled part. There is no customer
  facing explanation of what a refusal cost.
- [x] 1.17 Order history and details. **built.** The Orders tab with the active
  order and past orders, a past order that names more than one shop when it came
  from more than one, and the tracking screen for details.
- [x] 1.18 Help. **built.** Call and WhatsApp from the order screens and from
  checkout, both from the `help_whatsapp_number` setting, with the order number
  in the message. With no number configured the controls are not drawn at all.
- [x] 1.19 Settings screen. **built.** Language (Arabic or English), the order
  update switch, the account, sign out and delete account. No theme row, because
  the app is light only.
- [x] 1.20 Offline and error states, push permission. **built**, with one gap in
  the wording of the task: the browse screens (home, vendor, search) and the
  orders screens carry the skeleton, empty, error and offline states from
  `shared_ui`, the cart carries its empty state and turns a refused placement
  into a sentence the customer can act on, and the push sheet explains itself
  before the system prompt. The cart has no offline state of its own: with no
  connection it keeps the fee from the vendor card and Place order reports the
  failure.
- [x] 1.21 Thin web slice for testing. **built.** `web/` has the admin and vendor
  dashboards behind the same repository, and `e2e/` drives them.
- [ ] 1.22 Beta distribution and a device test pass. **partly.** The Android
  lanes build the APK and the AAB and `docs/mobile-release.md` has the release
  steps. There is no recorded pass on a real Android and a real iOS device, and
  the iOS lane is off.
- [ ] 1.23 Service boundary. **partly.** `service_area_city` and
  `service_area_governorate` hold Arish and North Sinai (`0054`) and checkout
  shows them. `delivery_range_km` still has no value, so no address is out of
  range and nothing tests the three addresses the task names.
- [ ] 1.24 Weight items in the app. **not built.** The catalog drops every
  sold-by-weight item (`packages/catalog/lib/src/data/catalog_mapper.dart`) and
  `place_order` refuses one with `weight_item_not_supported`.
- [ ] 1.25 Scheduled orders in the app. **not built.** Checkout offers ASAP only.
- [x] 1.26 Pickup orders in the app. **built**, single vendor only: the delivery
  or pickup chips at checkout, the branch name and its address, no delivery fee
  row, the pickup steps from the config, and cash at the branch. Pickup with more
  than one vendor is refused in the app and off in the setting. Not on the card,
  though the task asked for both: the branch phone number and a directions link
  (`packages/cart/lib/src/presentation/widgets/pickup_point_card.dart` draws the
  name and the address and stops).

## Milestone 2: Driver side (rider mode inside the same app)

Not assessed in this pass. The rider side is `packages/rider` plus the migrations from `0084` on, and its own review owns these lines, so the boxes are left exactly as they were. `docs/open-items.md` carries the two rider gaps that are known open.

- [ ] 2.1 Rider mode toggle, locked until Ali approves the account. Any user can request driver mode in the app; Ali approves in the admin dashboard.
- [ ] 2.2 Riders are normal accounts (Google or Apple) approved by Ali. A rider linked to a vendor sees only orders from linked vendors, with no money for Ali, in the same app and the same screens as any rider.
- [ ] 2.3 Online/offline and start/end shift, with location written to one row per rider (latest only) at a set interval, only while online in a shift.
- [ ] 2.4 Rider order list: every online rider sees every order, sorted nearest first, takes orders when they want, no countdown, no offer timer, no radius [AGREED, Ali 3 Dec]. Two riders on one order is CLOSED: one rider per part, the order leaves the list once taken (rules-v1 Q52).
- [ ] 2.5 Server dispatch: an order appears in the rider list for every online rider, nearest first, no timers [AGREED]. Dispatch start: when the vendor accepts for orders that need preparation (also a part with a mixed order), at placement for orders that need none; in a multi-vendor order a rider is sent when the first vendor accepts, collects, then goes to the next [AGREED]. Own-rider vendor orders skip this.
- [ ] 2.6 Open list screen for unassigned orders.
- [ ] 2.7 Final price for weight items shown to the rider (amount to collect updates when the shop confirms) (after Q-N). Active order screen: customer and vendor details, call and WhatsApp both, pickup and delivery steps, status updates that trigger push.
- [ ] 2.8 Multi-vendor orders: pickup checklist per vendor.
- [ ] 2.9 Collect cash: enter amount collected, mark delivered; refused-by-customer flow with reason.
- [ ] 2.10 Rider cash ledger view: collected, earned, owed, settled (after Q-C).
- [ ] 2.11 Rider order history and shift summary.
- [ ] 2.12 Removed: no no-rider alert to Ali, he watches the live board [AGREED, Ali 3 Dec]. Manual assignment is task 3.2.
- [ ] 2.13 Battery and permission handling for location; clear explanation screens.
- [ ] 2.14 Rider app test pass with 5 real riders on real phones, plus dispatch simulation tests.

## Milestone 3: Admin dashboard (web, Ali only)

Not assessed in this pass. The dashboard is `web/src/features/admin-*`, and its own review owns these lines, so the boxes are left exactly as they were.

- [ ] 3.1 (needed early) Web app scaffold (React/Next.js, static export on Cloudflare Pages), admin login, Arabic and English with RTL, shared components, same rules as AGENTS.md.
- [ ] 3.2 (needed early) Live orders board with status, manual rider assignment, missed-vendor alert with sound.
- [ ] 3.3 (needed early) Vendors: create, edit, branches (hours, phones, location, prep time per branch), hours, delivery mode (platform or own riders), fee settings, busy status.
- [ ] 3.4 Menu and price approvals queue (approve or reject pending vendor edits, see before and after).
- [ ] 3.5 (needed early) Catalog tools: bulk import from price lists and menu data (photos turned into data happens outside the app; the dashboard imports the result), image upload with resize to R2.
- [ ] 3.6 (needed early) Riders: list driver-mode requests, approve or reject, link a rider to a vendor, see online status and shifts.
- [ ] 3.7 Customers: refusal flags, block and unblock, confirmation-call step for flagged customers before dispatch.
- [ ] 3.8 (after Q-C) Cash settlement: rider and vendor ledgers, settle-up screen, history.
- [ ] 3.9 (after Q-D) Promo codes: create platform promos (delivery fee or products), review and approve vendor promos.
- [ ] 3.10 (needed early) Settings and feature flags screen for every item in AGENTS.md Rule 5, with change history.
- [ ] 3.11 Reports: orders per day, delivery fees, rider cash owed, vendor totals; export to CSV.
- [ ] 3.12 Admin audit log for money and settings changes.
- [ ] 3.13 Admin test pass with real data.

## Milestone 4: Vendor dashboard (web, one dashboard for all vendors)

Not assessed in this pass. The dashboard is `web/src/features/menu`, `orders`, `branch`, `hours`, `promos`, `payouts`, `insights` and `branding`, and its own review owns these lines, so the boxes are left exactly as they were.

- [ ] 4.1 Vendor login and role-restricted access; a vendor sees only their own data.
- [ ] 4.2 (needed early) New-order alert: live update, repeating sound, push, works on a tablet; accept or reject; 2 minute backstop alert to Ali.
- [ ] 4.3 (needed early) Order list and details; preparation steps; mark ready.
- [ ] 4.4 Own-rider vendors: orders go to their linked riders (normal rider accounts) using the same rider screens; vendor or linked rider sets on the way and delivered through the status config; no ledger entry for Ali.
- [ ] 4.5 Menu and price editing; edits go to the approval queue and show pending state.
- [ ] 4.6 Item availability toggle (mark unavailable after order: the customer is told and the item is cancelled after 3 minutes, no customer decision) and the needs-preparation switch per product.
- [ ] 4.7 Opening hours, preparation time and busy mode (pause new orders), per branch.
- [ ] 4.12 Weight items: vendor sets the weight options, and confirms the final weight and price per order line before the order goes out for delivery; the change is saved with who and when, and the customer and rider see it (after Q-N).
- [ ] 4.14 Pickup orders in the vendor dashboard: mark Ready for pickup and Collected, pickup orders listed separately, no rider or dispatch.
- [ ] 4.13 Scheduled orders in the vendor dashboard: a Scheduled tab with upcoming orders, accept or reject if acceptance is needed, a reminder before the slot, closed-time handling (after Q-M).
- [ ] 4.8 (after Q-D) Vendor promos: create (percent, fixed or free delivery, promo period, single use or reusable), submit for approval.
- [ ] 4.9 Vendor balance view: food total owed to the vendor, settled history.
- [ ] 4.10 Installable web app (PWA) and tablet testing with sleeping screens and sound blocking.
- [ ] 4.11 Vendor test pass with 2 to 3 real vendors.

## Milestone 5: UI/UX polish (customer and rider apps)

Goal: a customer understands the app in one second. Everything below still uses
theme tokens, localization and `shared_ui`.

Home and hero
- [x] 5.1 Hero card on home: live order, then the last-order card, then the first
  promo for a new customer. Order again lives on the Orders tab.
- [x] 5.2 Active order card at the top of home with the current step, and how
  many bags have arrived when the order has more than one.
- [x] 5.3 Promo carousel under the hero; a tap opens the vendor or applies the
  code.
- [x] 5.4 Browse tiles. **built as two**, not four: restaurants, and market,
  supermarket and store together. A tile with nothing open under it is not drawn.
- [x] 5.5 Sections: Popular near you, New vendors, Open now. Closed vendors are
  dimmed with their opening time. Order again is not a home section.

Vendor and product
- [x] 5.6 Vendor page header: cover, name, open or busy badge, prep time, fee,
  call and WhatsApp, address, opening hours.
- [x] 5.7 Sticky menu section chips, quantity on the row, and the cart bar at the
  bottom.
- [ ] 5.8 Photography rules. Not a code task and not recorded in the repo.
- [ ] 5.9 Fee breakdown: items, delivery, discount, total, in EGP. **partly** on
  one point: an out-of-range extra arrives inside the delivery figure with no
  line explaining it (see `docs/open-items.md`).
- [x] 5.10 One-screen checkout with the address first and the promo field inline.
- [x] 5.11 Order again from history in one tap, with every vendor's items put
  back and the items the menu no longer has named as left out.
- [ ] 5.12 Status screen from the status config, with the part timeline and the
  cancel card. **partly**: the "about X min" estimate line is never shown,
  because nothing computes one.
- [x] 5.13 Help reachable on the order screens and at checkout.
- [x] 5.14 Empty, error and offline states in Arabic and English, from
  `shared_ui`, on the browse and orders screens; the cart has its empty state
  only, as 1.20 says.

Rider app UX
- [ ] 5.15 Rider home. Not assessed in this pass; see Milestone 2.
- [ ] 5.16 Offer card. The countdown ring this task asks for was removed from the
  product twice (no offer timers). Not assessed in this pass; see Milestone 2.
- [ ] 5.17 Active order screen. Not assessed in this pass; see Milestone 2.

General
- [ ] 5.18 Typography, spacing and icon consistency pass. **partly.** Tokens and
  one icon set are in place and `tools/check_web_tokens.sh` guards the dashboard.
  There is no recorded pass over the app screens.
- [ ] 5.19 Accessibility. **partly.** 48 px targets and labelled controls are
  used throughout `shared_ui`. No text scaling, contrast or screen reader pass is
  recorded.
- [ ] 5.20 Performance. **partly.** Launch time and the map are measured, with
  the numbers and the method in `docs/bench/` and `docs/map-performance.md`, and
  the dashboard queries are measured too. List scroll and image caching on slow
  data are not recorded.
- [x] 5.21 Skeleton loaders, transitions and haptics. **built.**
  `AppSkeletonGate` and the skeletons per screen, `packages/core/lib/src/theme/app_motion.dart`,
  `packages/core/lib/src/haptics`.
- [ ] 5.22 Usability test with real customers and riders. Not done.
- [ ] 5.23 Store assets. **partly.** The icon and lockup sets are in
  `docs/design/logo/final`, both listings are written in `docs/app-store/`, and
  no screenshots are taken.
- [x] 5.24 Cart icon in the browse headers. **built.** Top right of the home
  header, opposite the address, with the live item-count badge. The same button
  is available on the home map, search and the vendor cover; the vendor page
  keeps its bottom cart bar. Checkout and tracking show no icon.

## Open questions for Ali (answer before the tasks that name them)

- Q-A. CLOSED: one part per vendor, derived order status, append-only events,
  steps in a config table.
- Q-B. CLOSED: anyone requests driver mode, Ali approves.
- Q-C. CLOSED: the rider earns the delivery fee minus the commission percent.
- Q-D. CLOSED: percent, fixed and free delivery; one code per order; vendor
  discount first; single use or reusable per promo.
- Q-E. The dispatch radius is removed; out of range uses a per-km extra.
- Q-F. Launch date and the launch city name are still open. The seeded default
  for the service area is Arish, from `0054`.
- Q-G. Apple's rule on Sign in with Apple next to other social sign-in, and the
  Apple developer account and a Mac.
- Q-H. Sentry free plan limits and Egyptian card payments for provider signups.
- Q-I. CLOSED: riders sign in like anyone; vendor riders are linked rider
  accounts.
- Q-J. CLOSED: the estimate is prep time plus travel time from `eta_speed_kmh`;
  Popular near you ranks by orders in `popular_window_days`; the vendor page
  shows the fee as "from X" until the address is known. The estimate is defined
  and not computed: see 5.12.
- Q-K. Optional wireframes: they exist in `docs/wireframes`.
- Q-L. CLOSED for pickup being in v1. Pickup step names are settled in `0005`;
  the pickup no-show rule is not built.
- Q-M. CLOSED for scheduled orders as rules. Nothing of it is built; see 1.25.
- Q-N. CLOSED for weight items as rules. Nothing of it is built; see 1.24.
- Q-O. CLOSED: the id stays `com.jaylak.mobile`, the display name is Marketak.
- Q-P. CLOSED: secrets and the two projects, as in 0.30.
