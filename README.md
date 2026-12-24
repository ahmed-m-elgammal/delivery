# Marketak (ماركتك)

Delivery app for one city in North Sinai, Egypt. Cash on delivery, customer
and rider in one Flutter app, vendor and admin web dashboards, Supabase
backend.

Download: [App Store](https://apps.apple.com/eg/app/marketak-grocery-delivery/id6787903324) or [Google Play](https://play.google.com/store/apps/details?id=com.jaylak.mobile)

## Where it stands

Built and running against a real backend: the customer app end to end (guest
browsing, Google and Apple sign-in, the profile gate, map pin or typed address,
home and search, vendor pages with item choices, a multi-vendor cart, checkout
with pickup or delivery, promo codes, order tracking per vendor part, cancel,
history, order again, help by call or WhatsApp, settings and account deletion),
and the same app's rider side behind an approved role. `tasks.md` says what each
task does now; `docs/open-items.md` says what is agreed and still missing.

Agreed and not built: scheduled orders, items sold by weight, the
item-runs-out flow, the pickup no-show, the delivery estimate, and the
out-of-range note on the cart. Those are listed with their evidence in
`docs/open-items.md`, not hidden here.

## Read first

`AGENTS.md` (rules for every change), `tasks.md` (what is built, task by task),
`docs/spec-v3.1.md` (product behavior), `docs/schema-v1.md` (data model),
`docs/rules-v1.md` (business rules with worked examples),
`docs/admin-dashboard-v1.md` (the admin screens, their actions and the states
they are allowed on),
`docs/open-items.md` (what is open or parked).

## Layout

- `app/` — Flutter app (customer and rider), one binary, `com.jaylak.mobile`
- `packages/` — feature modules, `core`, `shared_ui`
- `web/` — admin and vendor dashboards
- `supabase/migrations/` — every schema change, one file each, applied in order
- `supabase/functions/` — `send-push`, `delete-account`, `invite-admin`
- `supabase/tests/` — plain-SQL tests run by CI on every change
- `workers/` — map tiles, menu photos, menu AI (Cloudflare)
- `e2e/` — the dashboards driven end to end
- `tools/` — CI and local check scripts

## Database locally

Any Postgres 16 with PostGIS works (for example the postgis/postgis:16-3.4
docker image). Then:

    tools/run_db_tests.sh "host=localhost port=5432 dbname=postgres user=postgres password=postgres"

This applies every migration and runs the SQL tests. On a Postgres without
PostGIS, pass `--no-postgis` for a syntax/logic smoke run (geography columns
become `point`; never use that mode for real validation).

## Money and rules in one breath

Integer piasters only, delivery fee rounds down (up is a dashboard setting),
other money rounds half up, the ledger and event tables are append-only, and
every number the business rules name is a row in the `settings` table.
