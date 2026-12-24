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

No database to install. This applies every migration and runs the whole SQL
suite in about twenty seconds, on the Postgres 16 the CI job uses, inside node:

    tools/run_db_tests.sh

The first run installs the engine into `tools/.db_local` (git-ignored, ~30 MB,
needs network once); after that it works offline. The suite is cumulative, the
way the project runs it: one session, later files using fixtures committed by
earlier ones, a privilege reset after every file, the API-role guard last. A
file that collides with an earlier file's fixture fails here, not on
marketak-test.

PostGIS is stood in for by `tools/sql/db_local_shim.sql`: the geography type,
`st_x`/`st_y`/`st_distance` (Vincenty, metres, as PostGIS returns for
geography), `st_makepoint`, `st_setsrid`, `st_geogfromtext`. The shim reports
PostGIS as installed, so the migrations and tests take the same branch they
take in production. It is not a geometry engine: a migration that needs one
fails with the call it cannot answer, and `tools/test_db_local_runner.sh`
fails earlier if a migration starts using something the shim does not cover.

A real server still works, and is what CI does:

    tools/run_db_tests.sh "host=localhost port=5432 dbname=postgres user=postgres password=postgres"

`--per-file` runs each file in its own session against a server. It is the
quickest way to see one file's own failure, and it hides cross-file collisions,
so nothing that mirrors CI should use it. `--no-postgis` is accepted and does
nothing now: the local run always stands PostGIS in.

## Money and rules in one breath

Integer piasters only, delivery fee rounds down (up is a dashboard setting),
other money rounds half up, the ledger and event tables are append-only, and
every number the business rules name is a row in the `settings` table.
