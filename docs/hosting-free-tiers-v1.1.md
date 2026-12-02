# Delivery app: hosting and free-tier options v1

Checked on 3 Dec 2026 against the official pages linked in each row. Limits change, so re-check the page before signing up. "Estimate" marks my own arithmetic, not a vendor number. Launch area: North Sinai governorate only (Ali, 3 Dec 2026). Load assumed: 40 to 50 orders a day, peaks over 100, 5 riders, growing.

Tags: AGREED = Ali said it. MY PICK = the assistant's proposal.

## Short answer

Spread across five providers, so no single outage or plan change takes everything down:

| Layer | Pick (MY PICK) | Fallback |
| --- | --- | --- |
| Database, API, realtime, server functions | Supabase Free | Neon Free (database only, more work) |
| Sign-in (Google, Apple) | Firebase Authentication | Supabase Auth |
| Push notifications [AGREED: Firebase] | Firebase Cloud Messaging | none needed, it is the agreed tool |
| Menu photos and backups | Cloudflare R2 | Supabase Storage (1 GB only) |
| Dashboards (vendor and admin) | Cloudflare Pages | Firebase Hosting (not checked) |
| Map tiles | Protomaps map file for Egypt, hosted on Cloudflare R2 | A paid tile provider (MapTiler Flex) |
| Crash and error monitoring | Firebase Crashlytics (app) and Sentry Developer (dashboards) | none needed |

## Layer by layer

### 1. Database, API, realtime, server functions: Supabase Free
Official limits ([supabase.com/pricing](https://supabase.com/pricing)): 500 MB database, 1 GB file storage, 5 GB egress, 50,000 monthly active users, unlimited API requests, 500,000 edge function calls a month, realtime 200 concurrent connections and 2 million messages a month, 2 free projects. Free projects are paused after 1 week of inactivity. Automatic backups are not included on Free (7 days of backups start on Pro, from $25 a month).

What breaks it and roughly when (estimates):
- Database size: an order with its items is a few KB, so about 3,000 orders a month is tens of MB a month. The 500 MB limit lasts a year or more at this volume. Catalog photos must not go in the database.
- Realtime messages: rider location pings are the danger. 5 riders pinging every 10 seconds for 8 hours is about 430,000 messages a month before fan-out, and 15 riders is over 1 million. Fix: write locations with normal requests and only use realtime for new orders and status changes.
- Realtime connections: 200 at the same time. Customers watching an order, riders, and vendor tablets all count. Likely hit at roughly 150 or more simultaneous app users.
- No backups on Free: this app holds the cash ledger. Schedule a nightly database dump to Cloudflare R2. This is a must, not an option.
- The pause rule only matters for the staging project, which will sit idle.
Fallback: Neon Free ([neon.com/docs/introduction/plans](https://neon.com/docs/introduction/plans)) gives 100 CU-hours a month per project and 1 GB storage, but compute scales to zero after 5 minutes idle and that cannot be turned off on Free, so the first request after a quiet period is slower. It is only a database: sign-in, realtime and functions would need separate work.
Upgrade point: when the app is making money, Supabase Pro at $25 a month removes the backup, size and connection worries.

### 2. Sign-in: Firebase Authentication [AGREED: Google and Apple only]
Firebase lists 50K monthly active users at no cost for authentication with Google and Apple sign-in ([firebase.google.com/pricing](https://firebase.google.com/pricing)). Phone SMS sign-in is billed per SMS and is not used here. Supabase lists a separate 50,000 allowance for third-party sign-in providers, so Firebase identities can be used with the Supabase database. I did not test that link. It keeps accounts in a different provider from the data. Fallback: Supabase Auth (50,000 monthly active users on Free), simpler, same provider as the database.
What breaks it: nothing at this scale.

### 3. Push notifications: Firebase Cloud Messaging [AGREED]
Listed as no-cost on Firebase's pricing page, no limit stated there ([firebase.google.com/pricing](https://firebase.google.com/pricing)). Crashlytics is also no-cost on the same page.

### 4. Menu photos and backups: Cloudflare R2
Free each month ([developers.cloudflare.com/r2/pricing](https://developers.cloudflare.com/r2/pricing/)): 10 GB stored, 1 million writes, 10 million reads, and no charge for data sent out to the internet. Resize photos on upload (about 100 to 200 KB each, estimate) and 10 GB holds tens of thousands of photos.
Firebase Storage was not chosen: its no-cost quota applies only to buckets in three US regions, per the same Firebase page, so it is not suited to users in Egypt.
What breaks it: 10 million reads a month, roughly 330,000 photo views a day, about 10 times this load (estimate). Note: R2 may ask for a payment method at signup even on the free tier. I did not verify that.

### 5. Dashboards: Cloudflare Pages
Free plan: 500 builds a month, 20,000 files per site ([developers.cloudflare.com/pages/platform/limits](https://developers.cloudflare.com/pages/platform/limits/)). Static files are served without request charges on Workers pages: "requests to static assets are free and unlimited" ([workers pricing](https://developers.cloudflare.com/workers/platform/pricing/)). Server-side code on the free plan is limited to 100,000 requests a day and 10 ms of CPU per request, so keep the dashboards as static web apps that call Supabase directly.
Not chosen: Vercel Hobby. Vercel's fair-use page says Hobby teams are restricted to non-commercial personal use and anything that takes payment or earns money needs Pro ([vercel.com/docs/limits/fair-use-guidelines](https://vercel.com/docs/limits/fair-use-guidelines)). A delivery business is commercial.
Caveat: I did not find an official Cloudflare statement on commercial use of the free plan. Confirm in Cloudflare's terms before launch.

### 6. Map tiles: Protomaps map file for Egypt on Cloudflare R2
The free public OpenStreetMap tile server is not meant for this: its policy says access can be blocked without notice, bans bulk or offline use, and warns commercial services that access may be withdrawn ([operations.osmfoundation.org/policies/tiles](https://operations.osmfoundation.org/policies/tiles/)). MapTiler's free plan is for "testing, PoC, prototyping, personal, or non-commercial use" ([maptiler.com/cloud/pricing](https://www.maptiler.com/cloud/pricing/)), and its free allowance is 100,000 requests a month, so it is out for a business.
Protomaps documents hosting its single-file map format on Cloudflare R2 and recommends R2 because there are no bandwidth fees ([docs.protomaps.com/pmtiles/cloud-storage](https://docs.protomaps.com/pmtiles/cloud-storage)). The map data stays OpenStreetMap, so this keeps the free map Ali agreed to.
Caveats: each tile request counts as one R2 read. The Flutter app needs a vector-tile map plugin, and I have not checked how mature the PMTiles support is, so test it first. Street data for Egypt can be patchy, so customers drop a pin [AGREED]. Fallback if it fails: a paid tile provider.

### 7. Monitoring: Crashlytics and Sentry
Crashlytics for the mobile app is no-cost ([firebase.google.com/pricing](https://firebase.google.com/pricing)). Sentry has a free Developer plan for one user with error monitoring ([sentry.io/pricing](https://sentry.io/pricing/)); its page lists 50K errors a month in the errors table, but I could not tell which plan that row belongs to, so check. Uptime pings: not researched.

## What breaks the free tier first, in order (estimates)

1. Backups: missing on day one. Fix before launch.
2. Realtime messages from rider location, if sent as realtime messages.
3. Realtime connections of 200 at once, at around 150 busy users.
4. Supabase 5 GB egress, if big lists or photos are sent from the database.
5. Database size of 500 MB, probably after a year or more.

## Egypt notes
- Map file: with one governorate, the Protomaps extract only needs North Sinai, so the file is far smaller than a country file and the R2 free storage and read limits are not a concern. The plan is otherwise unchanged. I did not check the OSM data coverage for North Sinai, so test that the map shows the streets and places customers need.
- Latency: I did not measure it. Choose the nearest Europe region offered by Supabase when creating the project and test from Cairo before launch. Cloudflare serves static files and photos from nearby locations.
- Payments: free plans mostly need no card, but Ali will want a card for upgrades and paid items. Some Egyptian cards decline foreign online payments, so a card that works internationally is worth setting up early. I did not verify per-provider rules.
- Store fees (from memory, not checked): Apple Developer is paid yearly and Google Play is a one-time fee. Also a domain name for the dashboards.

## Questions for Ali
1. OK with this spread (Supabase, Firebase, Cloudflare, Sentry), or would he rather keep fewer providers?
2. Does he have a card that can pay abroad in dollars, for the upgrade point and store accounts?
3. OK to pay for Supabase Pro ($25 a month, listed on its pricing page) once real orders flow, mainly for backups? Or keep Free plus our own nightly backups until then.
