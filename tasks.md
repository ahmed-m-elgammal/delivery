# tasks.md

Planning only for now. No feature code yet. Every task must follow `AGENTS.md` (MVVM + modular is rule 1, no hardcoded strings or themes, shared common widgets, 350 line cap). Product behavior comes from `docs/spec-v3.1.md`.

Legend: `[ ]` todo, `[x]` done. A task is done only when tested and rule-compliant.

Milestone order: 0 Foundation, 1 Customer app, 2 Driver side, 3 Admin dashboard, 4 Vendor dashboard, 5 UI/UX polish. Milestones 1 and 2 need orders to flow, so the small slices of milestones 3 and 4 marked "(needed early)" are built just in time, with the full dashboards finished in their own milestones.

## Milestone 0: Foundation

- [ ] 0.1 Repo structure: `app/` (Flutter), `packages/` (feature modules, `core`, `shared_ui`), `web/` (dashboards), `supabase/` (migrations, functions), `docs/`.
- [ ] 0.2 Flutter project with the module skeleton: `auth`, `catalog`, `cart`, `orders`, `rider`, `settings`, each with `data`, `domain`, `presentation` and one public export file.
- [ ] 0.3 State management and DI choice for ViewModels (one pick, documented in `docs/`), plus a ViewModel base class and example screen with a unit test.
- [ ] 0.4 Localization: Arabic and English ARB files, RTL verified, language switch, a lint or script that fails on string literals in widgets.
- [ ] 0.5 Theme and design tokens in `core/theme`: colors, typography, spacing, radius, light and dark. Arabic-friendly font.
- [ ] 0.6 `shared_ui` starter set: primary/secondary/text buttons, text field, card, chip, badge, status pill, dialog, bottom sheet, app bar, empty state, error state, loader, snackbar, image with placeholder, price label, quantity stepper. Widget and golden tests in both languages.
- [ ] 0.7 CI (GitHub Actions): analyze, format, tests, 350 line check, hardcoded-string and hardcoded-color check, build for Android and iOS.
- [ ] 0.8 Supabase staging and production projects; migrations folder; environment variable handling and `.env.example`.
- [ ] 0.9 Database schema v1 from the spec data model: customer, vendor, catalog item (with pending edits), cart and order, order item, rider, shift, dispatch offer, cash ledger entry, promo code, settings and flags, notification. Money in integer piasters.
- [ ] 0.10 Row Level Security policies and tests for every table and every role (customer, rider, vendor, admin).
- [ ] 0.11 Settings table seeded with all spec defaults (see AGENTS.md Rule 5) and a typed settings client.
- [ ] 0.12 Auth: Firebase Auth for Google and Apple linked to Supabase (verify the link works before building on it; fallback is Supabase Auth). Role claims.
- [ ] 0.13 Firebase project, FCM, Crashlytics setup; Sentry for web.
- [ ] 0.14 Nightly database backup to Cloudflare R2, with a tested restore.
- [ ] 0.15 Map spike: North Sinai Protomaps file on R2 plus the Flutter vector map plugin; confirm PMTiles support works, otherwise pick the paid tile fallback. Test the pin-drop with real North Sinai addresses early.
- [ ] 0.16 Server-side fee engine (flat and per-distance, straight-line x1.3, multi-vendor additive and compounding, out-of-range rule) with unit tests from the spec examples.
- [ ] 0.17 Notification service: one server function sends a push on every order status change.
- [ ] 0.18 Developer docs: how to run locally, how to add a module, how to add a string, how to add a common widget.

## Milestone 1: Customer app

- [ ] 1.1 Splash, language choice, onboarding (short).
- [ ] 1.2 Guest browsing: home, vendors, search, no ordering. Ordering prompts sign-in.
- [ ] 1.3 Google and Apple sign-in; Apple sign-in must work on iOS.
- [ ] 1.4 Profile completion gate: name, phone, location pin. Cannot order until complete.
- [ ] 1.5 Location: map pin drop, saved address(es), distance calculation via the server fee engine.
- [ ] 1.6 Home: vendor types (restaurants, markets, supermarkets, other stores), vendor list sorted by open now, busy and closed states.
- [ ] 1.7 Search by vendor name, catalog and product name (Arabic and English, tolerant of spelling and Arabic letter variants).
- [ ] 1.8 Vendor profile page: name, type, opening hours, preparation time, phone number (tap to call and WhatsApp), address, catalog sections.
- [ ] 1.9 Product list and product details with photo, price, options if the spec adds them (none agreed yet, ask before adding).
- [ ] 1.10 Cart: quantity edit, one vendor by default; multi-vendor behind the feature flag with the max-vendors setting; mixed platform and own-rider cart blocked with a clear message.
- [ ] 1.11 Checkout: address, delivery fee breakdown including multi-vendor extra and out-of-range higher fee shown before ordering, promo code, cash on delivery note, place order.
- [ ] 1.12 Promo codes: enter code, show discount, validation errors in plain language (vendor promos only on that vendor's items).
- [ ] 1.13 Order tracking by status steps with push notifications (the seven steps; see Open question A below).
- [ ] 1.14 Cancel: whole order only, within the cancel window or until the vendor accepts.
- [ ] 1.15 Item unavailable after order: customer confirms or cancels that part.
- [ ] 1.16 Refused or undelivered order handling visible to the customer (delivery fee applies).
- [ ] 1.17 Order history and order details.
- [ ] 1.18 Help button opens Ali's WhatsApp with the order number prefilled.
- [ ] 1.19 Settings screen: language, theme, notifications, account, sign out, delete account.
- [ ] 1.20 Offline and error states on all screens; push permission flow.
- [ ] 1.21 (needed early) Minimal admin seed tooling so test vendors, catalogs and orders can be created before the dashboards exist.
- [ ] 1.22 Customer app test pass on a real Android and a real iOS device, Arabic and English.

## Milestone 2: Driver side (rider mode inside the same app)

- [ ] 2.1 Rider mode toggle, hidden or locked until Ali approves the account. A request-driver-access action for any user (see Open question B for how it is requested).
- [ ] 2.2 Rider accounts created by admin only; first login flow for them.
- [ ] 2.3 Online/offline and start/end shift, with location sent as normal writes only while online in a shift.
- [ ] 2.4 Offer screen: nearest free rider gets a timed offer (30 s default), accept or decline, countdown.
- [ ] 2.5 Server dispatch: nearest free rider within radius, next nearest up to 3 riders, then the open list for all riders; every number from settings. Own-rider vendor orders skip this.
- [ ] 2.6 Open list screen for unassigned orders.
- [ ] 2.7 Active order screen: customer and vendor details, call and WhatsApp both, pickup and delivery steps, status updates that trigger push.
- [ ] 2.8 Multi-vendor orders: pickup checklist per vendor.
- [ ] 2.9 Collect cash: enter amount collected, mark delivered; refused-by-customer flow with reason.
- [ ] 2.10 Rider cash ledger view: collected, earned, owed, settled (rider earnings rule is Open question C).
- [ ] 2.11 Rider order history and shift summary.
- [ ] 2.12 No-rider alert after the configured time (about 5 min) to Ali, with the manual-assign path.
- [ ] 2.13 Battery and permission handling for location; clear explanation screens.
- [ ] 2.14 Rider app test pass with 5 real riders on real phones, plus dispatch simulation tests.

## Milestone 3: Admin dashboard (web, Ali only)

- [ ] 3.1 Web app scaffold (React/Next.js, static export on Cloudflare Pages), admin login, Arabic and English with RTL, shared components, same rules as AGENTS.md.
- [ ] 3.2 Live orders board with status, manual rider assignment, no-rider and missed-vendor alerts with sound.
- [ ] 3.3 Vendors: create, edit, hours, delivery mode (platform or own riders), fee settings, busy status.
- [ ] 3.4 Menu and price approvals queue (approve or reject pending vendor edits, see before and after).
- [ ] 3.5 Catalog tools: bulk import from price lists and menu data (photos turned into data happens outside the app; the dashboard imports the result), image upload with resize to R2.
- [ ] 3.6 Riders: create accounts, online status, shifts, approve driver-mode requests.
- [ ] 3.7 Customers: refusal flags, block and unblock, confirmation-call step for flagged customers before dispatch.
- [ ] 3.8 Cash settlement: rider and vendor ledgers, settle-up screen, history.
- [ ] 3.9 Promo codes: create platform promos (delivery fee or products), review and approve vendor promos.
- [ ] 3.10 Settings and feature flags screen for every item in AGENTS.md Rule 5, with change history.
- [ ] 3.11 Reports: orders per day, delivery fees, rider cash owed, vendor totals; export to CSV.
- [ ] 3.12 Admin audit log for money and settings changes.
- [ ] 3.13 Admin test pass with real data.

## Milestone 4: Vendor dashboard (web, one dashboard for all vendors)

- [ ] 4.1 Vendor login and role-restricted access; a vendor sees only their own data.
- [ ] 4.2 New-order alert: live update, repeating sound, push, works on a tablet; accept or reject; 2 minute backstop alert to Ali.
- [ ] 4.3 Order list and details; preparation steps; mark ready.
- [ ] 4.4 Own-rider vendors: mark on the way and delivered; their riders see only their orders; no ledger entry for Ali.
- [ ] 4.5 Menu and price editing; edits go to the approval queue and show pending state.
- [ ] 4.6 Item availability toggle (mark unavailable after order and ask the customer).
- [ ] 4.7 Opening hours, preparation time, busy mode (pause new orders).
- [ ] 4.8 Vendor promos: create (percent or fixed, expiry, per-customer limit), submit for approval.
- [ ] 4.9 Vendor balance view: food total owed to the vendor, settled history.
- [ ] 4.10 Installable web app (PWA) and tablet testing with sleeping screens and sound blocking.
- [ ] 4.11 Vendor test pass with 2 to 3 real vendors.

## Milestone 5: UI/UX polish (customer and rider apps)

Goal: a customer understands the app in one second. Fewer words, clear pictures, big targets, same pattern everywhere. Everything below still uses theme tokens, localization and `shared_ui`.

Home and hero
- [ ] 5.1 Hero area on the home screen: one clear action first. Order again for returning customers (last order, one tap to cart), active promo for new customers.
- [ ] 5.2 Active order card pinned at the top of home with the current status step.
- [ ] 5.3 Promo banners carousel from platform and approved vendor promos, tap goes to the vendor or applies the code.
- [ ] 5.4 Category tiles with icons and photos for restaurants, markets, supermarkets and stores.
- [ ] 5.5 Sections: Order again, Popular near you, New vendors, Open now. Closed vendors are dimmed with their opening time.

Vendor and product
- [ ] 5.6 Vendor page header: cover photo, name, open or busy badge, prep time, delivery fee, tap-to-call and WhatsApp buttons, address, opening hours.
- [ ] 5.7 Sticky category tabs and quick add button on product cards; show the cart total bar at the bottom.
- [ ] 5.8 Good food photography rules: consistent aspect ratio, image placeholders, fast loading.

Cart and checkout
- [ ] 5.9 Fee breakdown that is easy to read: items, delivery, extra vendor, out-of-range note in plain language, total in EGP.
- [ ] 5.10 One-screen checkout with address first, no surprises; promo field with one-tap apply.
- [ ] 5.11 Reorder from history with one tap; unavailable items are flagged clearly.

Tracking and trust
- [ ] 5.12 Status steps screen with big icons, plain words and the estimated time; push text matches the step.
- [ ] 5.13 Help button always reachable on order screens.
- [ ] 5.14 Friendly empty, error and offline illustrations and messages in Arabic and English.

Rider app UX
- [ ] 5.15 Rider home: big online/offline switch, current shift, today's earnings and cash owed at a glance.
- [ ] 5.16 Offer card readable in 3 seconds: distance, pickup, drop-off area, fee, countdown ring.
- [ ] 5.17 Active order screen with one big next-step button and one-tap call or WhatsApp.

General
- [ ] 5.18 Typography, spacing and icon consistency pass against the tokens; dark theme pass.
- [ ] 5.19 Accessibility: text scaling, contrast, screen reader labels, 48 px targets.
- [ ] 5.20 Performance: startup time, list scroll, image caching on slow mobile data.
- [ ] 5.21 Skeleton loaders and smooth transitions; haptics on key actions.
- [ ] 5.22 Usability test with 5 real customers and 5 riders in North Sinai, fix the top issues.
- [ ] 5.23 Store assets: icon, screenshots in Arabic and English, store listings for Google Play and the Apple App Store.

## Open questions to settle before the tasks that need them

- A. The spec says the order has seven steps but does not list them. Ali must confirm the seven steps before 1.13, 2.7 and 5.12.
- B. How a user requests driver mode, and how it works with Google and Apple sign-in (spec open item 4). Needed before 2.1.
- C. How rider earnings are calculated, and whether the rider keeps the rest of the delivery fee after Ali's commission (spec open item 2). Needed before 2.10 and 3.8.
- D. Promo funding and promo types are unconfirmed defaults (spec open item 3). Needed before 1.12, 3.9, 4.8.
- E. Dispatch radius and the double-fee rule are defaults; Ali operates one city for now, so the defaults stay as they are until real data says otherwise.
- F. Launch date is open. Not needed to start.
- G. Check before the iOS build: Apple's rule on sign in with Apple when other social sign-in is offered, and the Apple developer account and a Mac for builds.
- H. Check before launch: Cloudflare free plan commercial-use terms, R2 card requirement, Sentry free plan limits, Egyptian card payments for provider signups.
