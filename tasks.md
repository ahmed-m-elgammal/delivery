# tasks.md (Marketak ماركتك)

Planning only for now. No feature code yet. Every task must follow `AGENTS.md` (MVVM + modular is rule 1, no hardcoded strings or themes, shared common widgets, 350 line cap). Product behavior comes from `docs/spec-v3.1.md`.

Legend: `[ ]` todo, `[x]` done. A task is done only when tested and rule-compliant.

Milestone order: 0 Foundation, 1 Customer app, 2 Driver side, 3 Admin dashboard, 4 Vendor dashboard, 5 UI/UX polish. Milestones 1 and 2 cannot run end to end without a thin web slice, so these tasks are tagged "(needed early)" and are built first, with the full versions finished in M3 and M4: 3.1 web scaffold, 3.2 live board with manual assign, 3.3 vendor create and edit, 3.6 rider create and approve, 3.10 settings edit, 3.5 image upload, 4.2 and 4.3 vendor accept and ready, and the 2 and 5 minute alerts (2.12 and 4.2).

Questions that must be answered by Ali before the tasks that need them are in "Open questions" at the end. Where a task says "after Q-x", do not start it before that answer.

## Milestone 0: Foundation

- [x] 0.1 Repo structure: `app/` (Flutter), `packages/` (feature modules, `core`, `shared_ui`), `web/` (dashboards), `supabase/` (migrations, functions), `docs/`.
- [ ] 0.2 Flutter project (Android application id `com.jaylak.mobile`, agreed by Ali; the same value as the iOS bundle id is my assumption, confirm before the first iOS build; firebase apps and Sign in with Apple use the same id) with the module skeleton: `auth`, `catalog`, `cart`, `orders`, `rider`, `settings`, each with `data`, `domain`, `presentation` and one public export file. Full module list: `auth`, `profile`, `location`, `catalog`, `cart`, `promo`, `orders`, `rider`, `notifications`, `help`, `settings`. Feature to feature dependency only through the other module's public domain API, no cycles (CI check), UI never shared.
- [ ] 0.3 State management and DI choice for ViewModels (one pick, documented in `docs/`), plus a ViewModel base class and example screen with a unit test.
- [ ] 0.4 Localization: Arabic and English ARB files, RTL verified, language switch, a lint or script that fails on string literals in widgets. The app name Marketak / ماركتك lives in the localization files and one brand config; the same for app display names on Android and iOS.
- [ ] 0.5 Theme and design tokens in `core/theme`: colors, typography, spacing, radius, light only (Ali 52079461; dark theme dropped). Arabic-friendly font.
- [ ] 0.6 `shared_ui` starter set: primary/secondary/text buttons, text field, card, chip, badge, status pill, dialog, bottom sheet, app bar, empty state, error state, loader, snackbar, image with placeholder, price label, quantity stepper. Widget and golden tests in both languages.
- [ ] 0.7 CI (GitHub Actions, partial: file-size, secrets and full db migration + SQL test jobs run; analyze/format/Flutter build and module checks come with task 0.2): analyze, format, tests, 350 line check on hand-written source, tests and migrations (generated files, lockfiles, docs, fixtures and goldens excluded via `tools/generated_paths.txt`), module dependency and cycle check, hardcoded user-visible string and hardcoded color check, build for Android and iOS. Before iOS builds: Apple developer account and a Mac (or a cloud Mac build service) are decided and ready.
- [ ] 0.8 Supabase staging and production projects; migrations folder; environment variable handling and `.env.example`. Check whether Cloudflare account signup (R2, Pages) asks for a card that works from Egypt, and confirm the commercial-use terms of the Cloudflare free plan.
- [x] 0.9 Database schema v1 (full design in docs/schema-v1.md; one generic vendor entity for all vendor types, AGREED) (after Q-C for ledger tables, after Q-D for promo tables; otherwise build those tables last behind a flag) from the spec data model: customer, vendor, catalog item (with pending edits), cart and order, order item, rider, shift, dispatch offer, cash ledger entry, promo code, settings and flags, notification. Status design [MY PICK]: an order has one part per vendor, each part has its own status; the order status is derived from its parts; every status change is an append-only event row (status code, actor, time); status steps live in a config table (code, order, who can set it, customer text key), not a hardcoded enum. Riders are normal users with an approved driver role, optionally linked to a vendor (rider-to-vendor link). Money in integer piasters only. Delivery fee rounding: down by default, up as a dashboard setting [AGREED]; other money rounds nearest, half up [AGREED]. Rider location is one row per rider, updated in place.
- [ ] 0.10 Row Level Security policies and tests (policies written for every table and role in 0017; role-based behavior tests still to write) for every table and every role (customer, rider, vendor, admin).
- [ ] 0.11 Settings table seeded (done: 0010 seeds all defaults, typed server readers; the app-side typed client is still open) with all spec defaults (see AGENTS.md Rule 5) and a typed settings client.
- [ ] 0.12 Auth [SUPERSEDED, Ali 56516301: Supabase Auth directly, no Firebase link; Firebase is for push only; see decisions-log]: Firebase Auth for Google and Apple linked to Supabase (verify the link works before building on it; fallback is Supabase Auth). Role claims (customer, rider, vendor, admin). Riders sign in like anyone else. Sign in with Apple setup (Apple developer account, Apple's rule on offering it next to Google sign-in checked).
- [ ] 0.13 Firebase project, FCM, Crashlytics setup; Sentry for web. Crashlytics is
in the app (`docs/crashlytics.md`; a release-build crash is still to confirm on a
phone) and Sentry for the web dashboards is open, so the box stays unticked until
Sentry lands.
- [ ] 0.14 Nightly database backup to Cloudflare R2, with a tested restore. Confirm if R2 needs a card at signup.
- [ ] 0.15 Map spike (R2 setup as in 0.8): North Sinai Protomaps file on R2 plus the Flutter vector map plugin; confirm PMTiles support works, otherwise pick the paid tile fallback. Test the pin-drop with real addresses from the launch city early. Name the city in this task once Ali gives it (launch is one city in North Sinai, exact city and service boundary deferred).
- [x] 0.16 (rules in docs/rules-v1.md) Server-side fee engine (flat and per-distance, straight-line x1.3, multi-vendor additive and compounding, out-of-range rule) with unit tests from the spec examples.
- [ ] 0.17 Notification service: one server function sends a push on every status event. The push carries the status code plus a localization key from the status config table, and the app renders the localized text; no translated text is sent from the server.
- [x] 0.19 Server: server-side promo validation and order totals (vendor promos only on that vendor's items, single-use or reusable-until-expiry per promo, promo period) (Q-D closed).
- [x] 0.20 Server: fee rounding rule, integer piasters, applied once at the end, covered by tests. Delivery fee: down by default, up as a dashboard setting [AGREED]. Other money: nearest, half up [AGREED]. Per-km fee is a base plus a dashboard per-km rate [AGREED].
- [x] 0.21 Server: cash ledger entries written on delivery and on refusal. Own-rider vendors and pickup orders write none [AGREED]. Rider earning entry: delivery fee minus the commission percent [MY PICK], from settings; vendor-linked riders earn nothing from the platform.
- [ ] 0.22 Server: refusal counting (counting + flag trigger done and tested in 0016; approval gate, debt block and waive still open) inside a rolling window (90 days setting) and a flag after the configured count (2), plus the approval gate that holds a flagged customer's order hidden from the vendor until Ali approves. Customer debt (food plus fee for non-returnable items, fee only for returnable) in the ledger, blocks the next order until settled, admin can waive. Returnable versus non-returnable is the needs-preparation switch [AGREED, Q53].
- [ ] 0.23 Server: scheduled job for the vendor missed-order alert (2 minutes) times from settings. There is no no-rider alert [AGREED].
- [ ] 0.24 Server: rider location endpoint that updates one row per rider in place at a set interval.
- [x] 0.25 Schema: vendor branches table (hours, phones, location, prep time), order parts reference a branch; settings for branches.
- [x] 0.26 Schema: weight items (unit, vendor-set weight options, ordered weight, confirmed weight, estimated and final price, set by and time); changes to the final price are append-only events and feed the ledger with the final amount (after Q-N).
- [ ] 0.27 Schema and server: scheduled orders, same day only (scheduled slot start and end on the order's own day, vendor acceptance state, dispatch start time, cancel cutoff); a scheduled job that releases the order to the vendor and dispatch at the right time, using settings for lead times (after Q-M). Dispatch, alerts and the 2 minute vendor alert follow the release time, not the order time.
- [ ] 0.28 Catalog import format: adapt the friend's restaurant, grocery and store JSON schemas (see docs/schema-review-friend-json-v1.md) as the bulk import format; no pharmacy shape.
- [x] 0.29 Schema and config: order type (delivery or pickup) per order part; pickup parts have no rider, no dispatch, no delivery fee and no ledger entries (customer pays the vendor at the branch, MY PICK, confirm); a pickup status flow in the status config table (for example Placed, Accepted, Preparing, Ready for pickup, Collected), step names after Q-L.
- [ ] 0.30 Secrets handling [AGREED, Ali 3 Dec]. In the repo only `.env.example` (names, no values) and `.gitignore` entries for every `.env*` file. Real values never go in the repo, even a private one, and never in chat. Secrets to manage: Supabase URL and anon key (used by the apps), Supabase service_role key (server functions and CI only, never in an app), Supabase database password and project reference, Firebase service account (server push), Cloudflare R2 keys, Sentry token, Google and Apple sign-in client IDs, Apple developer keys, Android signing key and store upload keys. They live in GitHub Actions secrets (CI), Supabase secrets (server functions) and the vault for anything the assistant must use. CI fails if a secret-looking value is committed. Ali already created the Supabase, Firebase, Cloudflare, Sentry, Apple developer and Google developer accounts [AGREED, Ali 3 Dec]. Test Supabase project is named "marketak-test" and the real one "marketak" [SPEC PICK, delegated by Ali 3 Dec]. Signing keys (Android upload key, Apple keys) are backed up in Ali's vault plus one encrypted offline copy (password manager and a second location Ali controls), never in the repo [SPEC PICK, delegated by Ali 3 Dec]. Q-P closed.
- [ ] 0.31 Tests for the whole business model [AGREED, Ali 3 Dec], always run against a separate test Supabase project, never the real one. Three layers: (1) database tests for fee math, commission, ledger, status rules, cancel rules and security rules, using the worked examples in docs/rules-v1.md as exact cases; (2) app logic tests for view models and the fee display; (3) a few full flows on the test project: order to delivery, refusal, pickup, scheduled order, weight items. Tests for a rule are written only after Ali answers the open question for it; until then that rule has a placeholder marked pending. CI runs layers 1 and 2 on every change and layer 3 before a release. No test may use production data or keys.
- [ ] 0.18 Developer docs: how to run locally, how to add a module, how to add a string, how to add a common widget.
- [ ] 0.32 (built in the push PRs, open until verified on a phone) Push notifications app side (Ali 52379812): firebase_messaging in the app - permission request handling (Android 13+ and iOS), FCM token registration and refresh stored per device, foreground message display, notification tap routing to the right screen. Placeholder-targeted until the backend notification triggers exist (0.13, 0.17: the server sends status-code plus localization key, the app renders localized text).
- [ ] 0.33 OTA updates via Shorebird code push (Ali 52379812; both platforms, 57136831). Wired: `app/shorebird.yaml` (placeholder app_id until the one-off init workflow runs), release workflow for Android, patch workflow with version and description, the iOS release and patch lane on macos-26 switched off behind `IOS_RELEASE_ENABLED`, the rollout policy, and `docs/ota-updates.md`. Left: `shorebird init` in CI and its branch landed, the Android upload keystore secrets confirmed, a rehearsal release plus one patch proved on a real phone, then the Play account. iOS waits on the Apple Developer Program and the App Store Connect API key.

## Milestone 1: Customer app

- [ ] 1.1 Splash, language choice, onboarding (short).
- [ ] 1.2 Guest browsing: home, vendors, search, no ordering. Ordering prompts sign-in.
- [ ] 1.3 Google and Apple sign-in; Apple sign-in must work on iOS.
- [ ] 1.4 Profile completion gate: name, phone, address. Cannot order until complete. The map point is the normal path, not a condition of the address since 15 Dec 2026 (Ali, option 3): a typed address saves without one, the address screen and the gate say what that costs, and the rider card says there is no pin and to call on arrival (0175).
- [ ] 1.5 Location: map pin drop, saved address(es), distance calculation via the server fee engine.
- [ ] 1.6 Home: vendor types (restaurants, markets, supermarkets, other stores), vendor list sorted by open now, busy and closed states.
- [ ] 1.7 Search by vendor name, catalog and product name (Arabic and English, tolerant of spelling and Arabic letter variants).
- [ ] 1.8 Vendor profile page (with branches: pick or auto-pick the nearest open branch, per-branch hours, phone and address): name, type, opening hours, preparation time, phone number (tap to call and WhatsApp), address, catalog sections.
- [ ] 1.9 Product list and product details with photo, price, options if the spec adds them (none agreed yet, ask before adding).
- [ ] 1.10 Cart: quantity edit, one vendor by default; multi-vendor behind the feature flag with the max-vendors setting; mixed platform and own-rider cart blocked with a clear message.
- [ ] 1.11 Checkout: address, delivery fee breakdown including multi-vendor extra and out-of-range higher fee shown before ordering, promo code, cash on delivery note, place order.
- [ ] 1.12 (after Q-D) Promo codes: enter code, show discount, validation errors in plain language (vendor promos only on that vendor's items).
- [ ] 1.13 Order tracking driven by the status config table and the derived order status (default steps: Placed, Accepted, Preparing, Ready, Picked up, On the way, Delivered). Multi-vendor orders show each vendor part's status under the order. Customers get push plus a fetch on open, realtime only on the active-order screen. The screen renders whatever steps the config returns, so new steps need no app rebuild.
- [ ] 1.14 Cancel: whole order only, within 5 minutes or until the vendor accepts, whichever comes first.
- [ ] 1.15 Item unavailable after order: the customer is told, the item is cancelled after 3 minutes (setting), the rest of the order continues, no customer decision [AGREED, Ali 3 Dec].
- [ ] 1.24 Weight items in the app: weight options set by the vendor (typically 125 g, 250 g, 500 g, 1 kg), shown as an estimate with a clear "final price confirmed by the shop" note; after the shop confirms the final weight the customer sees the updated price in the order (after Q-N).
- [ ] 1.26 Pickup orders in the app: choose delivery or pickup at checkout, branch address and phone with a map pin and directions link, no delivery fee shown, pickup status steps from the config, ready-for-pickup push, cash paid at the branch.
- [ ] 1.25 Scheduled orders in the app (same day only, AGREED): choose ASAP or any time later today at checkout, no other days offered; if the vendor is closed at the chosen time the app tells the customer (block or offer another time, after Q-M), show the scheduled time on the cart, order and history, a clear cancel cutoff, reorder keeps the slot choice (after Q-M).
- [ ] 1.16 Refused or undelivered order handling visible to the customer (delivery fee applies).
- [ ] 1.17 Order history and order details.
- [ ] 1.18 Help button opens Ali's WhatsApp with the order number prefilled.
- [ ] 1.19 Settings screen: language, notifications, account, sign out, delete account. No theme row: the app is light-only (Ali 52079461).
- [ ] 1.20 Offline and error states on all screens; push permission flow.
- [ ] 1.21 (needed early) Thin web slice for testing: tasks 3.1, 3.2, 3.3, 3.5, 3.6, 3.10 and 4.2/4.3 in their first versions, so test vendors, catalogs and orders can be created and handled end to end.
- [ ] 1.22a Beta distribution: Google Play internal testing and TestFlight set up before the device test pass.
- [ ] 1.22 Customer app test pass on a real Android and a real iOS device, Arabic and English.

- [ ] 1.23 Before live ordering: confirm the service boundary with Ali (one city in North Sinai, exact city deferred). Test three addresses: one inside the city, one outside the city but inside North Sinai, and one inside the city but beyond normal rider range (this one must follow the out-of-range fee policy and not be blocked).

## Milestone 2: Driver side (rider mode inside the same app)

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

Goal: a customer understands the app in one second. Fewer words, clear pictures, big targets, same pattern everywhere. Everything below still uses theme tokens, localization and `shared_ui`.

Home and hero
- [x] 5.1 Hero area on the home screen: one card by priority, live order, then the last-order info card, then the first promo for a new customer. Order again stays on the Orders tab (Ali 52366683).
- [x] 5.2 Active order card pinned at the top of home with the current status step.
- [ ] 5.3 Promo banners carousel from platform and approved vendor promos, tap goes to the vendor or applies the code.
- [ ] 5.4 Category tiles with icons and photos for restaurants, markets, supermarkets and stores.
- [x] 5.5 Sections: Popular near you (popularity rule in Q-J), New vendors, Open now. Closed vendors are dimmed with their opening time. The Order again section is dropped: Order again lives on the Orders tab only (Ali 52366683).

Vendor and product
- [ ] 5.6 Vendor page header: cover photo, name, open or busy badge, prep time, delivery fee (under per-distance mode show "from X" until the address is known), tap-to-call and WhatsApp buttons, address, opening hours.
- [ ] 5.7 Sticky category tabs and quick add button on product cards; show the cart total bar at the bottom.
- [ ] 5.8 Good food photography rules: consistent aspect ratio, image placeholders, fast loading.

Cart and checkout
- [ ] 5.9 Fee breakdown that is easy to read: items, delivery, extra vendor, out-of-range note in plain language, total in EGP.
- [ ] 5.10 One-screen checkout with address first, no surprises; promo field with one-tap apply.
- [ ] 5.11 Reorder from history with one tap; unavailable items are flagged clearly.

Tracking and trust
- [ ] 5.12 Status screen with big icons and plain words, built from the status config; push text matches the step. Estimated time follows Q-J (preparation time plus travel time).
- [ ] 5.13 Help button always reachable on order screens.
- [ ] 5.14 Friendly empty, error and offline illustrations and messages in Arabic and English.

Rider app UX
- [ ] 5.15 Rider home: big online/offline switch, current shift, today's earnings and cash owed at a glance.
- [ ] 5.16 Offer card readable in 3 seconds: distance, pickup, drop-off area, fee, countdown ring.
- [ ] 5.17 Active order screen with one big next-step button and one-tap call or WhatsApp.

General
- [ ] 5.18 Typography, spacing and icon consistency pass against the tokens.
- [ ] 5.19 Accessibility: text scaling, contrast, screen reader labels, 48 px targets.
- [ ] 5.20 Performance: startup time, list scroll, image caching on slow mobile data.
- [ ] 5.21 Skeleton loaders and smooth transitions; haptics on key actions.
- [ ] 5.22 Usability test with 5 real customers and 5 riders in the launch city (name it once Ali gives it), fix the top issues.
- [ ] 5.23 Store assets (app name Marketak / ماركتك in both languages; listings use package `com.jaylak.mobile`; the id cannot change after publishing, see Q-O): icon, screenshots in Arabic and English, store listings for Google Play and the Apple App Store. Dependency: a privacy policy URL and terms page (Ali handles the legal side, we need the URLs before submitting).
- [ ] 5.24 Cart entry point: cart icon in the top right of the browse headers (home and vendor page), opposite the delivery address on home, with an item-count badge. The vendor page keeps its bottom cart bar. Checkout is the cart itself and tracking keeps the Help button there, so neither shows the icon. Badge count comes from the cart module. (Ali asked for the cart as an icon, 3 Dec; wireframes in docs/wireframes.)

## Open questions for Ali (answer before the tasks that name them)

- Q-A. CLOSED (3 Dec): status design is one part per vendor, derived order status, append-only events, steps in a config table [MY PICK, Ali asked for no-rebuild]. Only the default step names are still to confirm.
- Q-B. CLOSED (3 Dec): anyone requests driver mode, Ali approves, Google or Apple sign-in like everyone. Only the request screen text is left to design.
- Q-C. CLOSED (3 Dec, now SPEC PICK delegated by Ali 51984192; earlier Ali said "see what fits"): the rider earns the delivery fee minus the commission percent, settings-driven; vendor-linked riders earn nothing from the platform. Ali can still change it.
- Q-D. CLOSED (3 Dec, Ali 51989885 for one code per order and reuse; the rest SPEC PICK delegated by Ali 51992654): types percent, fixed, free delivery; the creator pays; one code per order; vendor discount first, then the code; single use or reusable until expiry chosen per promo. Max discount and total limit are optional per promo, a discount never takes a total below zero (SPEC PICK, delegated by Ali 51992654).
- Q-E. The dispatch radius is removed [AGREED]. Out of range uses a per-km extra, doubling is an option (rules-v1 Q44, SPEC PICK, delegated by Ali 51996583); the range distance is deferred by Ali (Q3).
- Q-F. Launch date is open. Not needed to start. The launch city name is also needed for 0.15 and 5.22.
- Q-G. Check before the iOS build: Apple's rule on Sign in with Apple when other social sign-in is offered (task 0.12), and the Apple developer account and a Mac (task 0.7).
- Q-H. Check before launch: Sentry free plan limits, Egyptian card payments for provider signups (tasks 0.8, 0.14, 0.15).
- Q-I. CLOSED (3 Dec): riders use Google or Apple like anyone; vendor riders are normal riders linked to the vendor, orders from linked vendors go to them with no money for Ali.
- Q-J. CLOSED [SPEC PICK, delegated by Ali 51996583]: the estimated delivery time is vendor preparation time plus travel time (distance x `distance_factor` divided by `eta_speed_kmh`, setting, default 25), shown as "about X min"; "Popular near you" ranks vendors by orders in the last `popular_window_days` (30) within the customer's area; the vendor page shows the fee as "from X" until the address is known. All dashboard settings.
- Q-L. CLOSED (3 Dec): pickup orders are in v1 (customer collects from the branch). Still to confirm: pickup step names, pickup cancel rule, pickup in multi-vendor carts, payment is cash at the branch.
- Q-M. CLOSED (3 Dec): scheduled orders follow rules-v1 Q28 to Q33, all dashboard settings [SPEC PICK, delegated by Ali 51996583]. Same day only and the whole-day window are AGREED.
- Q-N. CLOSED (3 Dec): weight items follow rules-v1 Q38 to Q40 [SPEC PICK, delegated by Ali 51996583]. The vendor's final weight and price stand [AGREED].
- Q-P. Secrets and test project (Supabase, Firebase, Cloudflare, Sentry, Apple and Google developer accounts: DONE, Ali created them). CLOSED 3 Dec: test project "marketak-test" (real "marketak"); signing keys backed up in Ali's vault plus one encrypted offline copy, never in the repo (SPEC PICK, delegated by Ali). Needed before 0.30, 0.31.
- Q-K. Optional: wireframes of the 4 key screens (home, vendor page, cart and checkout, order tracking) before 1.1.
- Q-O. CLOSED (3 Dec): the Android id stays `com.jaylak.mobile` and the display name is Marketak (AGREED). The id cannot change after the first store upload.
