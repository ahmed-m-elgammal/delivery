# AGENTS.md (Marketak ماركتك)

Rules for every human and AI agent working in this repo. Read this and `tasks.md` before changing anything. If a rule here conflicts with a request, stop and ask the owner (Ali) instead of picking a side.

Source of truth for product behavior: `docs/spec-v3.1.md`. Stack: `docs/tech-stack-v1.1.md`. Hosting: `docs/hosting-free-tiers-v1.1.md`. If code and spec disagree, the spec wins until Ali changes it. Never invent product behavior: anything the spec lists under Open items must be asked, not assumed.

App name: Marketak (Arabic ماركتك), agreed by Ali. The name lives in localization files and one brand config, never hardcoded in widgets. App id: `com.jaylak.mobile` (Android application id, agreed by Ali). The iOS bundle id uses the same value unless Ali says otherwise. Never change it after the first store upload. The id stays `com.jaylak.mobile` with display name Marketak (agreed) and never changes after the first store upload.

## Rule 1: MVVM and modular architecture

This is rule number one. Nothing overrides it.

- Every feature is its own module (Flutter package): `auth`, `profile`, `location` (map and pins), `catalog`, `cart`, `promo`, `orders`, `rider`, `notifications`, `help`, `settings`. Customer and rider code live in separate modules inside the one app.
- Inside a module: `data` (repositories, API clients, DTOs), `domain` (models, use cases if needed), `presentation` (views, ViewModels, widgets).
- Every screen has exactly one ViewModel. Views only render state and forward user events. No business logic, no API calls, no `if` on business rules in a view.
- ViewModels never import Flutter widgets or `BuildContext`. They are unit-testable with plain Dart.
- Modules talk to each other only through their public API (one exported file per module). No importing another module's internals. No circular dependencies.
- Shared code goes in `core` (theme, l10n, networking, errors, utils) and `shared_ui` (common widgets). Features never depend on each other's UI.
- Dependency direction: `app` -> feature modules -> `core` and `shared_ui`. Never the reverse.
- Feature to feature dependency is allowed only through the other module's public domain API (for example `cart` -> `catalog`). No cycles, checked in CI. UI is never shared between feature modules; shared UI goes in `shared_ui`.
- The same structure applies to the web dashboards: feature folders, one hook or store per screen for logic, components only render.

## Rule 2: No hardcoded strings or themes in Dart

- Every user-visible text comes from localization files (Arabic and English, ARB, one ARB set per feature module). No user-visible string literals in widgets, ViewModels, errors or notifications. Add the key to both languages in the same commit.
- Allowed outside localization, in a named constants file: route names, JSON and database keys, asset paths, log text, enum codes. These are never shown to users.
- Push notifications are sent by a server function and carry a status code plus a localization key. The app renders the localized text. No translated sentences are stored or sent from the server.
- One exception, by Ali on 25 Dec 2026: an announcement written in the admin console at `/admin/notifications`
  carries words. It stores the Arabic and the English text on the announcement row, and `send-push` sends each
  phone the language that phone reads, from `device_tokens.locale`. Nothing else may send sentences: an order
  push still sends keys only, and an announcement can never carry an order's status.
- Layout must be right-to-left safe: use directional values (`start`/`end`), never `left`/`right`. Test every screen in Arabic and English.
- Every color, text style, spacing, radius, elevation, duration and icon size comes from the theme or design tokens in `core/theme`. No `Color(0xFF...)`, no `TextStyle(fontSize: ...)`, no magic numbers for spacing in widgets.
- Light theme only for now (Ali, 3 Dec 2026, Telegram 52079461: "dark mode skip it for now"). Do not build dark theme variants until Ali reopens it; dark mode will then need its own contrast pairs, checked like the light ones.
- The same rules apply to the TypeScript web dashboards: user-visible text in translation files (Arabic and English, RTL), colors and spacing from design tokens, shared components for buttons and forms.
- Numbers, currency (EGP) and dates are formatted through shared formatters, never by string concatenation.
- Business values are never hardcoded: fees, percentages, radius, timers, limits and feature flags come from settings (see Rule 5).

## Rule 3: Common widgets first

- Buttons, text fields, cards, chips, badges, dialogs, bottom sheets, app bars, list tiles, empty states, error states, loaders, snackbars, image with placeholder, price label, quantity stepper and status pill live in `shared_ui`. Features use them and never rebuild them.
- Before writing a widget, search `shared_ui`. If a similar one exists, extend it with a parameter. If two features need the same thing, move it to `shared_ui`.
- Common widgets take only theme tokens and localized text. They have a loading state, a disabled state and a minimum 48 px tap target.
- Common widgets have widget tests and a golden or screenshot test in both languages.

## Rule 4: No god files

- Hard cap: 350 lines per hand-written source file, test file and SQL migration (Dart, TypeScript, SQL). Aim for far less.
- Over 350 lines means split it before merging. CI fails the build on any file over the cap.
- Excluded from the cap: generated files (for example `app_localizations_*.dart`, `*.g.dart`, `*.freezed.dart`), lockfiles, `package.json`, docs, fixtures and golden files. Generated files are listed in one config file, `tools/generated_paths.txt`, and must also carry a `GENERATED` header where the tool allows it, so CI can check both.
- One class per file for ViewModels, repositories and models. Large screens are split into small section widgets.
- Functions stay short and single-purpose. A ViewModel with too many responsibilities is split by use case.

## Rule 5: Settings and feature flags, not constants

From the spec, these are settings editable by Ali in the admin dashboard, never constants in code:
multi-vendor cart on/off and max vendors (3 or 5), extra vendor fee percent (starts 25), fee formula (additive or compounding), commission percent (global, about 20 to 30), delivery fee mode (one global setting, flat or per distance), base fee, per-km rate, vendor gap km (1), delivery fee rounding, out-of-range rule (open, rules-v1 Q3 and Q44), unavailable item cancel time (3 min), vendor alert (2 min), refusal flag count (2), cancel window (5 min).

## Rule 6: Product rules that must never be broken in code

- Cash on delivery only. No online payment code in v1.
- No medicine or prescription items. A pharmacy is a vendor kind selling health products only: shelf goods a customer can use without asking a pharmacist, and never a medicine, whatever the vendor uploads (Ali, 26 Dec 2026). The approval queue below is where a listing that breaks this is stopped before a customer sees it.
- Guests can browse but cannot order. New users cannot order until the profile is complete.
- Sign-in in the customer app is Google or Apple only, and there is no
  email-and-password sign-in anywhere in `app/` or `packages/`; adding one is a
  product decision, not a UI change. Email and password sign-in exists on the two
  web dashboards and nowhere else: staff accounts are created in Supabase
  Authentication and get their `public.users` row on the sign-in
  (`supabase/migrations/0191_profile_row_on_every_sign_in.sql`). An admin is a
  `user_roles` row granted by an existing admin, never an address or a domain.
- Driver mode is off for everyone until Ali approves the account in the admin
  dashboard, and every way in is his dashboard action, not a customer one: he
  creates the rider from an email on `/admin/riders/`, he approves a request the
  person sent from the app, or he makes an access code there that the person
  redeems (`supabase/migrations/0204_role_codes.sql`). The request row and the
  code field are drawn in the customer app only while the dashboard switch
  `rider_self_signup_enabled` is on, and it is off by default
  (`supabase/migrations/0205_rider_self_signup_switch.sql`). A code grants the
  rider role and nothing else; no code and no screen can grant admin.
- No order is ever blocked for being out of range. The customer sees the higher fee before ordering.
- Order tracking is status steps only. No live rider map for customers.
- Menu and price edits by vendors go live only after admin approval. Two vendor changes are the exception and go live at
  once, because Ali ruled them so on 16 Dec 2026 (through main, in answer to a review of every vendor-writable field):
  an item's picture, and the sold-out switch. Both are live by his word, not by oversight - do not "fix" either one into
  the queue. Everything else a vendor can change on an item (name, description, price and sizes, choices, add, remove,
  category move) is a row only an admin approves. The writers are `set_item_photo` (0195) and `set_item_availability`
  (0052) for the two live ones; every other change is an `item_edits` row applied by `approve_item_edit`.
- Own-rider vendors: no cash ledger entry for Ali, their riders see only their own vendor's orders, and a cart mixing platform delivery with an own-rider vendor is blocked.
- No order status changes without a push notification.
- The same rule read the other way: a push exists only because an order changed state. The orders trigger in
  migration 0047 is the only writer of a notifications row, so there is no test-send endpoint and no way to
  send a push that is not a real status change. Testing one means moving a real order's status on a phone that
  has granted notifications; the steps and the traps are in `supabase/functions/send-push/README.md`.
- Amended by Ali on 25 Dec 2026: the admin console can also send an announcement (`/admin/notifications`), a
  push that is not an order status change, because he asked for one. It does not loosen the order rule: an
  order push still exists only because an order changed state, the orders trigger in 0047 is still the only
  writer of an order's `notifications` row, and there is still no test-send endpoint for order status. An
  announcement is an `announcements` row plus a `push_dispatches` row of kind announcement, written by
  `send_announcement` (0340). It has no order and cannot carry a status.
- Order status is data, not code [MY PICK]: one part per vendor, each with its own status, the order status derived from its parts, every change an append-only event (status, actor, time), and the steps in a config table (code, order, who can set it, customer text key). Never hardcode the step list as an enum in the app, server or dashboards.
- Riders are normal users with an approved driver role. A rider linked to a vendor takes only that vendor's orders, with no money for Ali.

## Rule 7: Every behaviour is specified for four sides and the business model

Nothing new is built for one side and left for the others to discover.

- The four sides are the **customer**, the **vendor**, the **rider** and the **admin**. Each one gets its own way to do the thing and its own way to be told about it. A row in a table only one side can read is not a feature, it is half a feature.
- Where a side genuinely has nothing to do, the change says so and says why, in the PR. Silence is indistinguishable from an oversight.
- The business model is the fifth question: **who pays, who is paid, who is protected and who carries the risk.** Answer it against the item and cost line rules in `docs/rules-v1.md`, not against whichever side reported the problem. A behaviour that moves money without saying so is a defect even when the code is right.
- The test a reviewer applies, before approving: **what does the customer see, what does the vendor see, what does the rider do, what does the admin do, and where does the money go.** If any of the five has no answer, the change is not ready.

Why: refusal was built one side at a time, and the other sides arrived as an afterthought. A permission is not a screen, and a rule that lives on one side of the system is a rule the other three sides break by accident.

## Rule 8: A customer-facing line talks to the customer, never about the system

Every line a customer can read answers a question the customer has. It never reports what the platform is
missing, how much data we hold, how the app decided what to show, or what a screen could not do.

- Ali, 29 Dec 2026, on a screenshot of the map with a pill reading "5 shops are not on the map yet": "why me as
  customer want to see this." A shop the map cannot place is still a shop the customer can order from, so the
  map draws the shops it can place and the list carries every one of them. How many the map could not place is
  our gap to carry, not a number to hand a customer.
- The test before a line ships: **what can the customer do with this sentence?** If the only honest answer is
  "nothing, that is a shame", it does not go on their screen. Fix the data, or show them the next best thing,
  and say nothing about the gap.
- Errors the customer can act on stay, because they are about the thing the customer asked for and not about
  our data: "The map could not load" with Try again is theirs. "No shop has a location yet" is not.
- A line that only makes sense to someone who knows how the app works is a bug in the copy. Counts of things,
  words like "yet" about our own data, and anything a customer could not act on belong in the admin console.
- Both languages in the same commit: a line removed comes out of `catalog_en.arb` and `catalog_ar.arb` together,
  and the generated files come from `flutter gen-l10n`, never by hand.

Why: the pill was written by someone answering the question "what did the map leave out?" when the customer
was asking "where can I order from?". Two different questions, one screen, and the customer read ours.

## Backend, data and security

- Postgres on Supabase. Every schema change is a migration file in `supabase/migrations`, reviewed in a PR. Never edit the live database by hand.
- Row Level Security on every table, written and tested before any client reads it. The app never trusts the client: totals, fees, promos, dispatch and ledger entries are computed on the server.
- Money is stored as integer piasters only, never floats. Rounding is half up, applied once at the end of each fee calculation [MY PICK]. The ledger is append-only: corrections are new entries, never edits.
- Dispatch, timeouts and alerts run on the server, not in the phone.
- Rider location is one row per rider, updated in place (latest position only, no history) at a set send interval, and only while the rider is online in a shift [MY PICK]. Customers get status through push plus a fetch when they open the order; realtime is used only on the active-order screen and for new orders and status changes. This keeps within free tier limits.
- A nightly database backup to Cloudflare R2 is required from day one (Supabase Free has no automatic backups).
- No secrets in git. Keys live in environment variables or the provider's secret store. `.env` files are git-ignored; commit `.env.example` only. Never paste tokens in issues, logs, PRs or chat.
- Staging and production are separate projects. Never test against production data.

## Code quality

- Dart: null safety, `flutter analyze` clean, formatted with `dart format`. TypeScript: strict mode, lint clean.
- Every ViewModel and use case has unit tests. Fee math, dispatch order, ledger and promo rules are tested heavily with the spec's examples (for example 25 base, 25% extra, 3 vendors: additive 37.5, compounding 39.06).
- A database test file passes on its own: it creates every row it needs and never leans on rows an earlier file left behind. Both database jobs are gates, so a file that only passes inside the cumulative suite is red.
- Handle loading, empty, error and offline states on every screen using the shared widgets.
- Handle errors with typed results and user-friendly localized messages. Never show raw exceptions.
- No dead code, no commented-out code, no TODO without a `tasks.md` item.
- Add a package or service only if the tech stack doc allows it or Ali approves. Check its license and current free-tier limits first.

## Workflow

- Work milestone by milestone in `tasks.md`. Tick a task only when it is done, tested and meets all rules above.
- One small branch per task, a PR, CI green (analyze, tests, file-size check, hardcoded-string check) before merge.
- Screen work is delivered one screen per PR, and every screen PR carries a rendered screenshot of the screen (both languages) for Ali to review before the next screen starts (Ali, 3 Dec 2026, Telegram 52201666). Approved customer-flow order: login/signup, home (browse vendors), vendor page, cart, checkout, order tracking, profile. Rider app and dashboards start only after the customer flow works end to end.
- HARD RULE for every screen PR (Ali, 3 Dec 2026, Telegram 52204346): screens are built from shared_ui components (rules 1-4), no god files, clean architecture, clean code, and `flutter analyze` passes on every PR, `app/` included (enforced in CI). A screen PR that fails any of these does not merge.
- Commit messages say what and why in plain words.
- Keep docs current: if a decision changes, update the spec in `docs/` and say so in the PR.
- Free tiers change. Before relying on a limit, re-check the provider's official page.
