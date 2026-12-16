# Marketak (ماركتك)

Delivery app for one city in North Sinai, Egypt. Cash on delivery, customer
and rider in one Flutter app, vendor and admin web dashboards, Supabase
backend.

## Read first

`AGENTS.md` (rules for every change), `tasks.md` (milestones),
`docs/spec-v3.1.md` (product behavior), `docs/schema-v1.md` (data model),
`docs/rules-v1.md` (business rules with worked examples),
`docs/admin-dashboard-v1.md` (the admin screens, their actions and the states
they are allowed on).

## Layout

- `app/` — Flutter app (customer and rider)
- `packages/` — feature modules, `core`, `shared_ui`
- `web/` — admin and vendor dashboards
- `supabase/migrations/` — every schema change, one file each, applied in order
- `supabase/tests/` — plain-SQL tests run by CI on every change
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
