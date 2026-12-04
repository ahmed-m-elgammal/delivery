# Delivery app: tech stack proposal v1

One pick per layer. Tags: AGREED = Ali said it. MY PICK = the assistant's proposal, Ali can change it. Prices and free-tier limits of any service are not checked here and must be checked before committing.

## What is already fixed (AGREED)

- One app for customers and riders, with a driver toggle that stays off until Ali approves an account.
- MVVM with a modular structure.
- Firebase push notifications for status changes.
- Sign-in with Google or Apple only.
- Free map service for locations and distance only.
- Arabic and English, so right-to-left layout is required.
- A vendor dashboard and an admin dashboard.
- Egypt, one launch area (one city in North Sinai, exact city deferred), cash on delivery, about 40 to 100+ orders a day at the start, 5 riders.
- Small team and budget.

## Picks by layer

| Layer | Pick | Why |
| --- | --- | --- |
| Mobile app (customers and riders) | Flutter, one codebase for Android and iOS [MY PICK] | One app for both platforms. Good right-to-left support. Fits MVVM and modules. React Native is the alternative if Ali prefers the web ecosystem. |
| App structure [AGREED: MVVM + modular] | Feature modules as separate packages: auth, catalog, cart, orders, tracking, rider, settings. Each screen has a ViewModel. [MY PICK for how] | Keeps the customer and rider parts apart inside one app, and makes the toggle simple. |
| Dashboards (vendor and admin) | One web app, React with Next.js, two role areas [MY PICK] | One codebase for both dashboards. Works on a tablet at the restaurant. Installable as a web app so alerts and sound are easier. |
| Database | PostgreSQL [MY PICK] | Orders, cash ledger, settlements and reports are relational and need exact totals. |
| Backend platform | Supabase: Postgres, auth, realtime, file storage, server functions [MY PICK] | Gives the database, Google and Apple sign-in, live updates and image storage in one place, so a small team writes less backend. |
| Push notifications | Firebase Cloud Messaging [AGREED: Firebase push] | Triggered from a server function on every status change. |
| Sign-in | Google and Apple sign-in through the backend auth [AGREED: Google and Apple only] | Name, phone and location come from the profile, as Ali described. Apple sign-in is required on iOS when other social sign-in exists. |
| Native Google sign-in (Android) | google_sign_in 7.2.0, the official Flutter plugin (flutter/packages), BSD-3-Clause licence [AGREED: Ali 57549680, no Supabase address on screen] | Opens the system account picker instead of a browser page, then signs in to Supabase with the Google ID token. Native code, so it ships in a store release, never a patch. Needs the public OAuth web client id (GOOGLE_WEB_CLIENT_ID). Off when that id is empty. |
| Maps | OpenStreetMap data shown in the app with the flutter_map package [AGREED: free map] | Free. Customers drop a pin. The public OpenStreetMap tile server has a usage policy that does not allow heavy production traffic, so launch needs either a tile provider or our own tile hosting. See question 3. |
| Map tiles hosting | Self-hosted PMTiles file in Cloudflare R2, served by a small Cloudflare Worker (workers/map-tiles, wrangler as its dev tool); MapLibre GL JS on the web [AGREED: Ali "go" 59504368 on the self-hosted Cloudflare map plan, relayed by main] | Free tier, no bandwidth fees, same OpenStreetMap data. Answers question 3 (our own tile hosting). Worker deploys from GitHub Actions with a Cloudflare token. |
| Distance | Straight-line distance times about 1.3, computed in the database [AGREED] | No routing service cost. Can move to a road routing service later without changing the app. |
| Dispatch and timers | Server functions plus a scheduled job: orders listed for riders, nearest first, no countdown, no no-rider alert (AGREED), 2 minute vendor alert [MY PICK for how, behavior AGREED] | Timers must run on the server, not in the phone. |
| Vendor order alerts | Live update to the dashboard plus push plus a repeating sound, with the 2 minute backstop alert to Ali [MY PICK] | Browsers block sound and tablets sleep, so one channel is not enough. |
| Rider location | Location updates only while the rider is online in a shift [MY PICK] | Needed to sort the order list nearest first. Saves battery and avoids always-on tracking. No live map for customers [AGREED]. |
| Images | Photos uploaded to storage, resized on upload [MY PICK] | Menus are photos. Keeps the app fast on mobile data. |
| Languages | Arabic and English, with right-to-left layout from day one [AGREED] | Adding right-to-left later is expensive. |
| Crash and error tracking | Firebase Crashlytics for the app, Sentry for the dashboards [MY PICK] | Know about problems before riders and vendors call. |
| App updates over the air | Shorebird code push, Android and iOS [AGREED: Ali 52379812, both platforms 57136831] | Ships a Dart-only fix without a store review. Only builds made by `shorebird release` can be patched, so the release pipeline uses it from the first store build. Native code, assets and a Flutter version change still need a store release. Free tier covers 5,000 patch installs a month |
| Source and releases | One Git repository, automatic builds through GitHub Actions, a staging environment and a production one [MY PICK] | Safe changes during live orders. |

## Why not the alternatives

- All-Firebase (Firestore as the database): fast to start, but money totals, ledger and reports are harder, and costs depend on reads. Not chosen for that reason, a judgment call.
- Separate rider app: Ali chose one app with a toggle.
- Google Maps: Ali wants free.

## Questions for Ali

1. Both Android and iOS at launch, or Android first? Most riders may be on Android. iOS needs a paid Apple developer account and a Mac for builds, and Android needs a one-time Google Play account.
2. Flutter OK, or does he have a strong reason for another framework? This is the main thing that is hard to change later.
3. Maps: OK to start with a low-cost hosted OpenStreetMap tile provider, then host our own later, since the free public server is not meant for production?
4. Is a hosted backend (Supabase) OK, or must the data stay on a server he rents himself? He said he handles the legal side, so tell us if there is a rule we must follow.
5. Monthly budget ceiling for hosting and services at launch? Without a number, the stack above is chosen to start cheap and grow.

## Not decided here

Exact service plans and prices, server region, and the build plan. These come after Ali answers the questions above.
