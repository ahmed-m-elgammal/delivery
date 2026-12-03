# Marketak decisions log

Every decision locked in the repo, newest group last. "Ali" means his own answer or statement. "Delegated" means Ali told the assistant to decide and the assistant picked. Message IDs are Ali's Telegram messages. Date: 3 Dec 2026. Earlier decisions (branches, weight items, scheduled orders, pickup, app name, app id) are tagged AGREED in docs/spec-v3.1.md with their dates.

Open questions are only in docs/rules-v1.md section 0. A decision here is never changed without a new message from Ali.

| Message | Who decided | Decision | Where |
|---|---|---|---|
| 51858273 | Ali | No assumptions: anything not decided stays an open question | AGENTS.md |
| 51869540 | Ali | Plan secrets handling and tests for the whole business model; only .env.example and .gitignore in the repo | tasks 0.30, 0.31 |
| 51872739, 51874045 | Ali | Supabase, Firebase, Cloudflare, Sentry, Apple and Google developer accounts are already created | tasks 0.30 |
| 51877883 | Delegated | Test Supabase project "marketak-test", real one "marketak"; signing keys backed up in Ali's vault plus one encrypted offline copy | tasks 0.30 |
| 51898443 | Ali | Flat fee is an option and the default; per-km is an option; multi-vendor flat: v1 25, v2 25 x 1.25, v3 25 x 1.50 | rules 1 |
| 51902975 | Ali | Per-distance multi-vendor distance is vendor to vendor (from the previous vendor); backend calculates the fee before the order | rules 1 |
| 51907769, 51919608 | Ali | Customer pays the last figure as the total, not the sum (37.50 for 3 vendors) | rules 1 (Q43) |
| 51919608 | Ali | Per-km mode is base plus a dashboard per-km rate; step is 25% of the base per added vendor; delivery fee rounds down by default, up as a dashboard option | rules 1 (Q1, Q2) |
| 51933548 | Ali | Minimum delivery fee is the flat base | rules 1 (Q2) |
| 51933548 | Ali | Out-of-range distance decided later after he studies the map (deferred) | rules 1 (Q3) |
| 51938736 | Ali | Commission, rider earnings, promos and weight items round to nearest, half up; base fee is one global value; beyond 1 km between vendors: per-km rate on the gap plus the 25% step | rules 1 (Q1, Q2, Q45) |
| 51943159 | Delegated | Fee mode is one global setting (replaces "per vendor"); the 1 km vendor gap is a dashboard setting | rules 1 (Q46) |
| 51950067 | Ali | Offer time and no-rider timing are not hardcoded (later superseded, see 51969145 and 51973730) | rules 5 (Q47) |
| 51950067, 51953592 | Ali | Dispatch starts when the vendor accepts for orders that need preparation, at placement for orders that need none | rules 5 (Q14) |
| 51957401 | Ali | Each product has a "needs preparation" switch set by the vendor | rules 5 (Q48), schema items |
| 51957401 | Delegated | Multi-vendor customer cancel allowed while at least one vendor has not accepted | rules 6 (Q20) |
| 51950067 | Ali | If a vendor rejects its part of a multi-vendor order, the customer chooses to continue with the others or cancel all | rules 6 (Q21) |
| 51969145 | Ali | An unavailable item is cancelled after 3 minutes, customer is told, rest of the order continues, no customer decision | rules 6 (Q22) |
| 51969145 | Ali | Riders have no countdown and no offer timer | rules 5 |
| 51970964 | Ali | Multi-vendor: a rider is sent when the first vendor accepts, collects, then goes to the next | rules 5 (Q19) |
| 51973730 | Ali | Every online rider sees every order in the list, nearest first; no radius, no nearest-rider chain | rules 5 (Q51) |
| 51973730 | Ali | No alert to Ali when no rider takes an order; he watches the live board; manual assignment stays | rules 5 (Q50) |
| 51973730 | Ali | Mixed vendor part (made-to-order plus ready item): dispatch starts when the vendor accepts | rules 5 (Q49) |
| 51980875 | Ali | Refusals: if the item can be returned the customer pays the delivery fee; food-like items cannot be returned and the restaurant is not refunded again; he delegated the rest | rules 7 (Q24) |
| 51980875 | Delegated | Returnable item: rider returns it, vendor loses nothing, customer owes the delivery fee. Non-returnable item: customer owes food plus fee, platform pays the vendor in full | rules 7 (Q24) |
| 51980875 | Delegated | Rider earns as normal on a refusal (fee minus commission, Q11) | rules 7 (Q25) |
| 51980875 | Delegated | Customer debt sits in the ledger, must be settled before the next order, admin can waive | rules 7 (Q23) |
| 51980875 | Delegated | Rolling 90 days, flag at 2 refusals, both dashboard settings | rules 7 (Q26) |
| 51980875 | Delegated | A flagged customer's order is hidden from the vendor until Ali approves | rules 7 (Q27) |
| 51980875 | Delegated | Mixed cart: each item follows its own refusal rule | rules 7 |
| 51984192 | Ali | Returnable item means needs preparation is off; one switch, no separate returnable switch | rules 7 (Q53) |
| 51984192 | Delegated | Rider earns the delivery fee minus the commission | rules 3 (Q11) |
| 51984192 | Delegated | Default commission 25%, dashboard setting, range 20 to 30 | rules 3 (Q12) |
| 51984192 | Delegated | When a platform promo covers the delivery fee, commission is taken from the original fee | rules 3 (Q13) |
| 51992654 | Delegated | Promo types: percent off, fixed amount off, free delivery | rules 2 (Q7) |
| 51992654 | Delegated | The creator pays the promo: vendor promo by the vendor, platform promo by Ali | rules 2 (Q8) |
| 51989885 | Ali | One promo code per order (his "as you said" covered only this question) | rules 2 (Q9) |
| 51989885 | Ali | A code can be reused on later orders until the promo period ends, or single use: an option set per promo in the promo config | rules 2 (Q9), schema promos |
| 51992654 | Delegated | Vendor discount first, then the promo code on the new total | rules 2 (Q10) |
| 51992654 | Delegated | Each promo has an optional maximum discount and an optional total use limit, set in the promo config | rules 2 (Q54) |
| 51992654 | Delegated | A discount never takes a total below zero | rules 2 (Q55) |
| 51996583 | Delegated | Delivery fee is not split over vendor parts; commission, rider earning and ledger entries once per order (Q5) | rules 1 |
| 51996583 | Delegated | Out-of-range extra is added once for the out-of-range part, never multiplied by steps (Q6) | rules 1 |
| 51996583 | Delegated | Out of range uses a per-km extra (rate defaults to the per-km rate); doubling is an option; the range is deferred by Ali (Q3) (Q44) | rules 1 |
| 51996583 | Delegated | First vendor's fee is base plus per-km rate on its distance to the customer (Q45) | rules 1 |
| 51996583 | Delegated | Own-rider vendors: only linked riders see the order, first to take it wins, vendor can assign one (Q18) | rules 5 |
| 51996583 | Delegated | A taken order leaves the list; one rider per part; admin can reassign (Q52) | rules 5 |
| 51996583 | Delegated | A no-preparation part counts as accepted at placement in a multi-vendor order (Q49) | rules 5 |
| 51996583 | Delegated | Scheduled: riders see it 30 minutes before, once the vendor accepted (Q28) | rules 8 |
| 51996583 | Delegated | Scheduled: free cancel until 60 minutes before, then the Help button (Q29) | rules 8 |
| 51996583 | Delegated | Scheduled: earliest time 60 minutes from now (Q30) | rules 8 |
| 51996583 | Delegated | Scheduled: closed-vendor times cannot be picked (Q31) | rules 8 |
| 51996583 | Delegated | Scheduled: nothing after midnight (Q32) | rules 8 |
| 51996583 | Delegated | Scheduled: vendor sees it right away, alert clock starts 60 minutes before (Q33) | rules 8 |
| 51996583 | Delegated | Pickup steps: placed, accepted, preparing, ready for pickup, collected (configuration) (Q34) | rules 9 |
| 51996583 | Delegated | Pickup cancel: 5 minutes or until accepted (Q35) | rules 9 |
| 51996583 | Delegated | Pickup no-show: marked after 60 minutes, counts as a refusal, no ledger entry (Q36) | rules 9 |
| 51996583 | Delegated | Pickup only in single-vendor carts (setting off) (Q37) | rules 9 |
| 51996583 | Delegated | Weight: shop can change until the rider picks up (pickup: until ready) (Q38) | rules 10 |
| 51996583 | Delegated | Weight: push and order screen for the customer, order screen for the rider (Q39) | rules 10 |
| 51996583 | Delegated | Weight: percent promo on the final price (Q40) | rules 10 |
| 51996583 | Delegated | Rider cannot delete the account with unsettled cash (Q41) | rules 11 |
| 51996583 | Delegated | Vendor alert repeats every 2 minutes until accepted or Ali acts (Q42) | rules 12 |
| 51996583 | Delegated | Estimated time = prep time plus travel time; Popular near you by orders in the last 30 days; vendor page fee shown as from X (Q-J) | tasks Q-J |
| builder (PR #2) | Builder MY PICK, flagged for Ali | Ledger account_type gains 'platform' (commission entries) with the nil uuid as the platform account; schema-v1 listed only rider/vendor/customer | 0008, 0015 |
| builder, delegated by Ali (52047441) | SPEC PICK delegated by Ali | Per-distance vendor-to-vendor gap: beyond vendor_gap_km the WHOLE gap is charged per km (no free first km), plus the 25% step; the 1.3 factor applies to the gap too | 0013 (Q45) |
| builder (PR #2) | Builder MY PICK, flagged for Ali | Compounding with per-distance legs: first-leg fee x (1+pct)^(n-1) + gap extras; the spec defines compounding only for the flat example | 0013 |
| builder (review round 3) | Builder MY PICK, flagged for Ali | Rider cash is debited per platform-delivery part he collected; the whole-order fee (Q5) rides with the first delivered platform part that has a rider; refusal commission is scoped to the first refused part so it never collides with a delivery commission | 0020 |
| builder (review round 4) | Builder proposal, covered by Ali's delegation 51996583 | Rider cash_collected is what the customer actually pays: per-part items after vendor discounts plus the fee after its discount (orders.delivery_discount) on the first delivered platform part with a rider; a platform-funded promo writes a promo_cost entry (L3) | 0024 |
| builder (review round 3) | Builder proposal, covered by Ali's delegation 51996583 | Fixed promo with applies_to both: products discounted first, the remainder to the delivery fee; products plus delivery discount capped at the promo value | 0021 (item 10) |
- 2026-12-03 [builder proposal, covered by Ali's delegation 51996583; reviewer round 5 on PR #6]: order_parts.discount split into vendor_discount (vendor-funded) and promo_discount (platform-funded product promo). vendor_food_due subtracts vendor_discount only; rider cash_collected subtracts both; a platform-funded promo books promo_cost = sum(promo_discount) + delivery_discount. New server function apply_promo_to_order prices a placed order with price_promo and writes promo_id, discount_total, delivery_discount and the per-part split (pro rata, last part takes the rounding remainder), so orders.delivery_discount always comes from server pricing. Checkout (task 1.11) calls apply_promo_to_order alone: it prices, writes and redeems in one transaction (review round 5).
| 52111229 | Ali | Brand is red accents, not blue; crimson family (distinct from Talabat orange-red); palette lives in docs/design/tokens.json v2 with WCAG AA enforced in CI | docs/design |
| 52116946 | Ali | Logo D "Speed M" is the final Marketak logo, on the crimson palette; final artwork in docs/design/logo/final | docs/design |
| AGREED, Ali 52118458 | Ali confirmed the rule | All-terminal mixed orders derive to delivered if at least one part delivered, else cancelled | 0026 (item 6) |
| 52201666 | Ali | Screens are built one per PR in the approved customer order (login/signup, home, vendor page, cart, checkout, order tracking, profile) with a rendered screenshot per screen PR sent to Ali before the next screen; rider app and dashboards after the customer flow works | AGENTS.md workflow |
| 52204346 | Ali | HARD RULE: screen work uses shared_ui components, no god files, clean architecture and code, and flutter analyze passes on every PR (app/ included, enforced in CI) | AGENTS.md workflow, ci |
| 52207415 | Ali | First screen slice: splash + login/signup with Lottie animations ("a live app is a good app"); red splash direction chosen, login composition from his reference with the Arabic tagline, in the crimson brand | app screens |
| 52327382 | Ali | Home screen header icon/logo is the capital-M Speed M mark from the final brand artwork (docs/design/logo/final/marketak_icon.png); brand assets consolidated into packages/shared_ui/assets/brand (reviewer nit on PR #31) | app screens, shared_ui |
| 52348125 | Ali | Home screen must match the agreed wireframes (docs/wireframes/1-home.png): cart is a header icon with a badge, not a bottom tab; three bottom tabs (home, orders, profile) | app screens |
| 52366683 | Ali | Home last-order card shows info only; the Order again action moves to the Orders screen when it is built | app screens |
| 52367558, 52370168 | Ali | Orders screen built next, before the vendor page (Ali asked to see it); it carries the Order again action moved off home (52366683), matching docs/wireframes/6-orders.png | app screens |
| 52379812 | Ali | App must support push notifications and OTA updates: FCM (firebase_messaging) app-side slice after the current screen flow (permission + token registration, placeholder-targeted until backend triggers exist), OTA via Shorebird code push as its own later slice (needs Ali's Shorebird account signup) | tasks 0.32, 0.33 |
| 52390653 | Ali | Every screen that can be empty gets a designed empty state (AppEmptyState, crimson brand, Lottie accent where it fits) with a useful call to action; shipped per screen, empty-state screenshots included with screen previews | app screens |
| 52401086 | Ali | Vendor info card: name, category line, Open/Closed pill (no exact hours, busy counts as open), prep time, delivery fee, who delivers (vendor riders vs Marketak fleet); no rating anywhere since ratings are not built | catalog vendor info card |
| 52402895 | Ali | Home vendor list cards use the same info block: logo block, name, category line, Open/Closed badge, prep time, delivery fee pill, who delivers, promo pill when a vendor has a discount; no rating; bottom nav stays 3 tabs | home vendor cards |
| 52413705 | Ali | Vendor page v2: full-bleed cover with back/cart overlay buttons, info card with logo block (Open/Closed badge), name, categories, who-delivers pill and delivery-fee/time tiles (rating tile skipped), section chips, menu items as full-width rows with bilingual description lines; promo progress bar deferred until real promo logic exists | catalog vendor page |
| 51996583 (review nit on PR #35) | Delegated | Promo/discount strings are backend-rendered: digits appear exactly as the dashboard entered them, no Arabic-Indic conversion (unlike prices) | promo fixtures and pills |
| 52472429 | Ali | Bottom-nav Home tab icon is the Speed M brand mark (marketak_mark.png, trimmed tintable glyph from the final brand artwork), Talabat-style; label stays Home/الرئيسية, active = white mark on the crimson pill, inactive = neutral gray | bottom nav (home_screen.dart) |
| 52467270 | Ali | Guest mode: browsing (home, vendors, menus) stays open with no sign-in; Orders and Profile tabs show a designed sign-in prompt for guests; every cart entry (home header, vendor cover, cart bar) routes guests to sign-in first | session seam (home_screen, orders_body, main.dart) |
| 52467270 (follow-up) | Delegated | Known limitation of the guest seam: sign-in uses pushReplacement, so a guest who tapped cart on a vendor page loses that page and lands on a fresh Home after sign-in; when real auth wiring lands, the flow should return them to where they were | app/main.dart (auth wiring backlog) |
| 52643226, 52645790 | Ali | Order notes: one optional order-level field on checkout named "Special request (optional)" (AR طلب خاص (اختياري)), with a scannable hint ("No spicy, extra bread, call me when you arrive"); per-item notes explicitly deferred | cart screen (SpecialRequestField) |
| 52643226 (schema direction) | Delegated | The order-level note maps to one orders.note column whose migration lands with the checkout backend PR; order_items.note stays unused while per-item notes are deferred (Ali's call), even though the schema already models it | docs/schema-v1.md (checkout backend PR) |
| 52780749 | Ali | Every screen must adapt to phones and tablets so nothing looks stretched or broken; on wide screens content sits in a centered column with a capped max width (the standard delivery-app answer), with grids/adaptive layouts only where more space earns it | core layout tokens (AppLayout tabletBreakpoint + maxContentWidth), shared_ui AppContentWidth, per-screen goldens at phone and tablet |
| 52820698 | Ali | Token discipline is a standing rule: no hardcoded theme values (spacing, sizes, breakpoints, widths) in screens, everything centralized in theme/core tokens for reuse — matches the existing AppSize/AppTheme convention and the size gate | core (AppLayout, AppSize), size gate |
| 52847765 | Ali | Dashboard stack locked: one web app in Next.js (React) with vendor and admin role areas, confirming tech-stack-v1.1.md | docs/tech-stack-v1.1.md (dashboard build, later) |
| 52847765 | Ali | Dashboard Supabase usage must stay within plan limits (egress, log queries): live order updates via Supabase Realtime subscriptions, never polling; log/audit views paginated and filtered server-side; query counts and payload sizes kept small. On record now so it shapes the design; dashboard work does not start yet | docs/tech-stack-v1.1.md (dashboard build, later) |
| 52855425 | Ali | Dashboard track starts: step 1 is the Next.js app shell, the vendor login screen and the live incoming-orders screen (accept/reject, new-order alert), built screens-first on fixture data with a preview of every screen before the next one | web/, tasks.md 4.1 and 4.2 |
| builder, PR #47 | Builder MY PICK, flagged for Ali | The dashboard lives in `web/` (the folder AGENTS.md and web/README.md already reserve for the dashboards) instead of a new `apps/` tree | web/ |
| 52950802 | Ali | Vendor sign-in is email and password, sized for a shared restaurant tablet; the "Google or Apple only" rule was written for the customer and rider app and is not applied to the dashboard. Confirmed as final: the Supabase auth wiring will use email and password | web/src/features/auth |
| builder, PR #47 | Builder MY PICK, flagged for Ali | The vendor dashboard is Arabic-first with an English switch and a full RTL mirror; the wireframe is drawn in English and says every label comes from both translation files | web/src/i18n |
| builder, PR #47 | Builder MY PICK, flagged for Ali | The wireframe's column headers count 2 new orders while drawing one card; the build counts what is actually on the board so the tiles, the columns and the cards always agree | web/src/features/orders |
| 52924138 | Ali | Dashboard users are not technical: the UI must be understandable in seconds mid-rush. One obvious primary action per order, large touch targets, plain everyday Egyptian Arabic with no technical or business jargon, and states that read at a glance. Applies to the product voice of every dashboard screen | web/src/i18n (all copy), web/src/components/ui (48px tap targets) |
| 52934328 | Ali | The dashboard must work on phones, not only desktop and tablet: every screen adapts to phone widths, and the board goes to a single column with the stat tiles in two rows | web/src/components/ui/app-shell.module.css, web/src/features/orders/presentation/components/orders.module.css, web/src/features/auth/presentation/components/login.module.css |
| builder, PR #47 | Builder MY PICK, flagged for Ali | Order numbers stay in Latin digits inside Arabic copy (#1042, not ١٠٤٢), because the number is the label a vendor reads out to the courier; every other number (prices, counts, minutes) follows the Arabic locale | web/src/i18n/ar.ts, web/src/features/orders |
| builder, PR #49 | Builder MY PICK, flagged for Ali | Pausing new orders offers three lengths: half an hour, one hour, or until the branch closes today. "Until the end of the day" means the closing time on the day's row, not midnight | web/src/features/branch/domain/branch-status.ts |
| builder, PR #49 | Builder MY PICK, flagged for Ali | Opening-hours pickers step every 30 minutes and read as a clock (١٠:٠٠ ص), because a vendor on a phone should not type a time | web/src/features/branch/domain/branch-status.ts |
| builder, PR #49 | Builder MY PICK, flagged for Ali | The week starts on Saturday, the way the Egyptian working week does, not on Sunday or Monday | web/src/features/branch/domain/branch-status.ts |
| builder, PR #49 | Builder MY PICK, flagged for Ali | Opening hours, the open switch and the pause are local state in this build, and Save only marks the changes as saved. Nothing is written to the server until the settings API is wired | web/src/features/branch/presentation/BranchStatusProvider.tsx |
| builder, PR #49 | Builder MY PICK, flagged for Ali | Screen changes are full page loads in the static export, so a pause set on one screen does not survive a move to another until the branch flag is stored server-side. The pause still expires on its own | web/src/features/branch/presentation/BranchStatusProvider.tsx |
| builder, PR #50 | Builder MY PICK, flagged for Ali | An item that runs out stays on the menu marked "خلص" instead of being deleted, so the vendor turns it back on with one switch when it is back | web/src/features/menu |
| builder, PR #50 | Builder MY PICK, flagged for Ali | The menu list is read a page at a time (eight items), with search and the category filter narrowing the query, so the screen already has the shape of the server-side paged read | web/src/features/menu/domain/menu.ts |
| builder, PR #50 | Builder MY PICK, flagged for Ali | Turning an item off is local state in this build and writes nothing yet; the switch is here so the flow can be reviewed before the menu API exists | web/src/features/menu/presentation/useMenu.ts |
| builder, PR #46 | Builder MY PICK, flagged for Ali | Promo apply stays a separate Apply button next to the field (the #46 build), not the wireframe's Apply-inside-field: bigger, more obvious tap target, matches Ali's clarity rule. Ali 52950802 was his email+password sign-in approval and his delegation of the Apply-button UX call | cart promo row |
| PR #48 order placement | Delegated | Order placement pre-backend: the cart Place order button writes a PlacedOrder (vendor count, item count, grand total, special-request note) through OrdersRepository.placeOrder; the fake orders repository (new orders_testing.dart, fixtures moved out of the catalog fake) counts order numbers up from 1043 and makes the placed order the in-flight one; the cart clears, promo and note reset, and the screen swaps to a designed success state (Done pops home) until the tracking screen lands (tasks 5.12) | orders domain, cart screen |
| PR order placement | Delegated | OrdersRepository exposes a revision listenable bumped on every placement (the Supabase Realtime subscription bumps it later, 52847765); the orders view model refetches on every bump, because the home IndexedStack keeps the orders tab's state alive and a first-load-only fetch would never show a just-placed order | orders repository seam |
| PR order placement | Delegated | Known pre-backend split: the home active-order card still comes from the catalog fake's fetchHome fixture, so it keeps showing fixture order 1042 until the real backend unifies order data; the orders tab reads the orders seam and does show placed orders | app/main.dart composition root |
| builder, PR #51 | Builder MY PICK, flagged for Ali | The "items out" count covers the whole menu, not just the filtered page, because it reads as "how much of my menu is off right now" rather than a count of what is on screen | web/src/features/menu/presentation/components/MenuView.tsx |
| builder, PR #51 | Builder MY PICK, flagged for Ali | Promo codes stay in Latin letters inside Arabic copy, the same way order numbers do, because a customer types the code and the vendor reads it aloud | web/src/features/promos |
| builder, PR #51 | Builder MY PICK, flagged for Ali | Creating a promo is not in the dashboard yet: the button is visibly disabled and the line beside it says to ask support, so it never reads as a working action | web/src/features/promos/presentation/components/PromosView.tsx |
| builder, PR #51 | Builder MY PICK, flagged for Ali | Turning a promo off is local state in this build and writes nothing yet | web/src/features/promos/presentation/usePromos.ts |
| builder, PR #51 | Builder MY PICK, flagged for Ali | A promo switch only moves between live and draft. A code waiting for Marketak approval, a rejected code and an ended code show their state in a pill and the switch is disabled, so the vendor never sees a control that pretends to change something | web/src/features/promos/domain/promos.ts, web/src/features/promos/presentation/components/PromosView.tsx |
| builder, PR #51 | Builder MY PICK, flagged for Ali | A free-delivery code reads "توصيل مجاني" rather than a percent or an amount, because the free delivery is what the customer gets | web/src/features/promos/domain/promos.ts |
| builder, PR #51 | Builder MY PICK, flagged for Ali | An ended code keeps its row marked "خلص وقته", is left out of the live count and cannot be switched back on, so the vendor sees what finished without it looking like a live offer | web/src/features/promos/domain/promos.ts, web/src/features/promos/presentation/components/PromosView.tsx |
| builder, PR #51 | Builder MY PICK, flagged for Ali | Following Ali's phone rule (52934328), the phone nav is a two-column grid of all six screens instead of a sideways scrolling row, so every screen is one tap away at 390px in both languages | web/src/components/ui/app-shell.module.css |
