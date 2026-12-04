# Production go-live

For Ali. Plain steps to put the dashboards and the app on a real Supabase
project and start using them. Written on 4 Dec 2026 against the repo as it is
on `main`; every step names the screen or file it was checked against.

Two rules for this document: it names secrets and variables but never holds
their values, and nothing here is pasted into chat, a PR or an issue.

Part 12 lists the places where the repo cannot do the step yet. Read it first
if you want to know what is missing before you start.

## 1. Create the production Supabase project

1. Sign in at supabase.com, then New project.
2. Name it `marketak-production`, keep the organisation you already use, and
   choose the region closest to Egypt from the list Supabase shows. Our
   connection helper already tries the Middle East (`me-central-1`) and
   Frankfurt (`eu-central-1`) poolers first, so either is a good pick
   (`tools/supabase_conn.sh`).
3. Let Supabase generate the database password and save it in your password
   manager now. It is shown once.
4. Wait until the project says it is healthy.

## 2. Collect the five values

| What | Where to find it |
| --- | --- |
| Project URL (`https://<ref>.supabase.co`) | Project Settings, API |
| Publishable key (`sb_publishable_...`) | Project Settings, API |
| Project reference (the `<ref>` in the URL) | the URL itself, or Project Settings, General |
| Database password | the one you saved in step 1.3 |
| Personal access token | Account, Access Tokens, generate one |

The publishable key is public by design: it ships inside the dashboard bundle
and the app. The database password and the access token are not: they never go
in a file in the repo, a screenshot or a chat message.

## 3. Put the values in GitHub

Repo, Settings, Secrets and variables, Actions. Add each one as a **secret**
unless the table says variable.

| Name | Kind | Read by |
| --- | --- | --- |
| `SUPABASE_URL` | secret | web build, app build, menu photo gateway, verify |
| `SUPABASE_PUBLISHABLE_KEY` | secret | web build, app build, verify |
| `SUPABASE_PROJECT_REF` | secret | migrations, function deploy, verify, seed scripts |
| `SUPABASE_DB_PASSWORD` | secret | migrations, function deploy, seed scripts |
| `SUPABASE_ACCESS_TOKEN` | secret | function deploy, verify, seed scripts |
| `CLOUDFLARE_API_TOKEN` | secret | dashboards deploy, workers, map tiles |
| `CLOUDFLARE_ACCOUNT_ID` | secret | same |
| `FCM_SERVICE_ACCOUNT_JSON` | secret | push function (`send-push`) |
| `SUPABASE_DB_HOST` | variable | migrations: `host:port` of the pooler; leave empty to let the script probe |
| `GOOGLE_WEB_CLIENT_ID` | variable | app build, Google sign-in |
| `MAP_TILES_URL`, `MAP_ASSETS_URL` | variable | web build; copy them from the map tiles workflow summary |
| `MENU_PHOTOS_URL` | variable | web build; copy it from the menu photos workflow summary |
| `DASHBOARD_ORIGIN` | variable | menu photo gateway: the dashboard address it answers |

**Read this before you fill the table in.** The repo today has exactly one set
of these names, and every script and workflow uses it for the test project:
the migration job, the nightly SQL suite, the dashboards build and the app
build all read the same values. If you point them at production, CI starts
applying migrations and running the SQL tests against production data, which
AGENTS.md forbids ("Staging and production are separate projects. Never test
against production data").

So the safe order is: leave the existing values alone, and add a second set for
production once the small workflow in part 4 exists. That workflow is a code
change, listed in part 12 as gap A.

## 4. Apply the migrations to production

There are 74 migration files in `supabase/migrations`, applied in filename
order. `tools/apply_migrations_supabase.sh` is the only thing that applies
them, and it keeps a ledger in `public._ci_migrations` with a fingerprint of
every file, so a re-run applies only what is new and refuses to continue if a
file changed after it was applied.

Where it runs today:

- `.github/workflows/ci.yml`, job `apply-migrations`: on every push to `main`.
- `.github/workflows/db-nightly.yml`: nightly at 02:17 UTC, then the SQL suite.

Both of them point at whatever `SUPABASE_PROJECT_REF` and
`SUPABASE_DB_PASSWORD` hold, and the script's own header says "the test
project only, never the real one".

What is needed for production (gap A): a second set of secrets, for example
`SUPABASE_PROD_PROJECT_REF`, `SUPABASE_PROD_DB_PASSWORD` and
`SUPABASE_PROD_DB_HOST`, and one workflow that runs the same script with those
values, started by hand (Actions, the workflow, Run workflow). The script
needs no change: it reads those three names and nothing else. Then going live
is: merge the migration to `main`, let CI prove it on the test project, then
run the production workflow once and read its last line.

Until that workflow exists, the two ways left both need care:

- Run `tools/apply_migrations_supabase.sh` from a computer that has git and
  psql, with the production values in the environment. One command, but it is
  a developer step.
- Paste the files into the Supabase SQL editor one by one in filename order.
  74 files, and the ledger has to be filled by hand afterwards. Not
  recommended.

## 5. Auth settings

In the Supabase dashboard, Authentication:

1. URL Configuration: Site URL is the dashboard address
   (`https://marketak-dashboard.pages.dev`, or your own domain once you add
   one). Add `https://<dashboard>/reset-password/` to the redirect list, or
   the "forgot password" mail lands on the wrong page.
2. Providers, Email: on. This is how staff sign in to the dashboards
   (email and password, `web/src/features/auth/data/supabase-auth.ts`).
3. Providers, Google: on, with the client id and secret from the Google Cloud
   console, and the authorised redirect URI
   `https://<ref>.supabase.co/auth/v1/callback`. The same web client id goes
   into the repo variable `GOOGLE_WEB_CLIENT_ID`, which the app build bakes in
   for Google sign-in.
4. If you turn off new sign-ups, the dashboards still work, because staff
   accounts are created by you (part 6).

Check it without touching anything: Actions, "Supabase verify", Run workflow.
It prints the project name, status and the auth switches, and no secrets
(`tools/verify_supabase_project.sh`).

## 6. Create the first admin account

1. Authentication, Users, Add user: your email, a password, and tick the box
   that confirms the address. A trigger on sign-up creates the matching row in
   `public.users` for you (`supabase/migrations/0039_profile.sql`).
2. Open the SQL editor and run this once, with your own email:

```sql
insert into public.user_roles (user_id, role, status, decided_at)
select id, 'admin', 'approved', now()
  from auth.users
 where email = 'you@example.com'
on conflict (user_id, role) do update
  set status = 'approved', decided_at = now();
```

3. Sign in at `https://<dashboard>/login/` and check you land on `/admin/`.
   A signed-in non-admin is sent to the vendor area instead
   (`web/src/features/auth/presentation/components/SessionGate.tsx`).

This SQL step is the one place a person writes to the database by hand, and
AGENTS.md says not to. It exists because there is no screen for granting the
first admin role. Treat it as a one-off and keep it to this one row; gap D in
part 12 covers the fix.

## 7. Set the business defaults

Sign in as the admin, open `/admin/settings/`. Every business number is a row
in `settings`, editable here, and every change is kept in the history tab.

Set these before the first order:

- `base_delivery_fee`: in piasters. 2500 is 25.00 EGP.
- `delivery_fee_mode`: `flat` or `per_distance`. Per distance also needs
  `per_km_rate`, `vendor_gap_km` and `distance_factor`.
- `delivery_range_km`: empty today. While it is empty nothing is out of range;
  once set, the out-of-range rule applies.
- `commission_pct`: the platform's share of the delivery fee.
- `cancel_window_min`, `help_whatsapp_number`: what the customer sees.
- `service_area_city` and `service_area_governorate`: already seeded as Arish
  and North Sinai (`supabase/migrations/0054_service_area.sql`). There is no
  screen for these two; changing them means SQL (gap E).

Categories are not a global list: each vendor's categories are created from
their own menu, and a category appears the first time an item in it is
approved (part 8).

## 8. Create the first vendor

1. Admin, `/admin/vendors/`, New vendor: name in Arabic and English, a slug
   (lowercase letters, digits, dashes), a type (restaurant, market,
   supermarket or store) and the delivery mode. It is created as a draft with
   one branch (`admin_create_vendor`).
2. Create the owner's login: Authentication, Users, Add user, their email and a
   password, confirmed. Dashboards sign in with email and password.
3. Give that profile a phone number, because the Assign owner box matches on
   phone and no dashboard screen sets one:

```sql
update public.users set phone = '01xxxxxxxxx'
 where email = 'owner@example.com';
```

4. Back on `/admin/vendors/`: type the owner's phone, press Assign owner, then
   Activate. Activation refuses a vendor with no owner login or no open branch
   (`vendor:needs_staff_and_branch`, `supabase/migrations/0055_admin_vendor_management.sql`).
5. The owner signs in at `https://<dashboard>/login/` and sets the branch up:
   `/branch/` for the pin on the map, the address and the prep time, `/hours/`
   for opening hours. The delivery fee and the range are computed from that
   pin, so nothing orders correctly until it is set.
6. The owner builds the menu at `/menu/`, or imports a sheet there. Either way
   the rows are queued, not live: AGENTS.md says vendor menu and price edits go
   live only after admin approval. You approve them at `/admin/approvals/`,
   which creates the category, the item and its prices
   (`approve_item_edit`, `supabase/migrations/0032_approve_item_edit.sql`).
7. Optional, both harmless to skip for the first order: `/promos/` for the
   vendor's offers, and the menu photo import on the same screen once the photo
   gateway is deployed.

## 9. Test one order

1. Install the app. Actions, "Android APK" gives a test build, but it is signed
   with a throwaway key, so it cannot update itself later. For a build you
   keep, use the Shorebird release workflow with the Android keystore secrets.
2. Sign in with Google. Complete the profile: the phone number there is what
   makes the account orderable, and it is the same field the vendor owner
   needed in step 8.3.
3. Save an address inside Arish, on the map.
4. Order one item from the new vendor, cash on delivery.
5. The vendor sees it on their board and accepts it. You see it on
   `/admin/board/`, and the money screens count it.
6. To take it out of the numbers, cancel it from the admin board
   (`admin_cancel_order`), or keep it and call it the first real order. Decide
   which before you start, so the first day's numbers mean something.

## 10. Publish the dashboards

`.github/workflows/web-deploy.yml` builds `web/` and publishes it to the
Cloudflare Pages project `marketak-dashboard` on every push to `main` that
touches `web/`. The build bakes the Supabase URL and publishable key in at
build time, so the published dashboards talk to whichever project those
secrets hold.

One Pages project and one pair of public keys means test and production
dashboards cannot both exist yet (gap B). Either add a second Pages project
and a workflow that builds with the production values, or decide that the test
project is retired and the repo's values point at production. Do not do the
second by accident: it also moves CI's database work onto production.

Your own domain is optional: Pages, the project, Custom domains.

## 11. Rollback

- Dashboards: Cloudflare Pages, the project, Deployments, pick the last good
  one, Rollback. A minute, no code.
- Settings: `/admin/settings/` keeps every change with the old and new value in
  its history tab. Set the value back there.
- Database: migrations are forward-only. There are no down files, and the
  ledger never re-applies a recorded name, so the way back from a bad
  migration is a new migration that reverses it, merged and applied like any
  other. If a migration destroyed data, the only way back is a backup:
  Supabase Free has no automatic backups, so take one (Database, Backups, or
  `pg_dump`) before any migration that changes or deletes rows. There is no
  nightly backup workflow in the repo yet, and AGENTS.md requires one from day
  one (gap F).
- App: a store build cannot be pulled back. Ship a fixed build; Shorebird can
  send a patch without a store review.

## 12. What still needs code

- **A. No production migration path.** One set of Supabase secrets, and the
  apply script is written for the test project. Needs a production secret set
  and a manual workflow that runs the same script. Small: about twenty lines of
  workflow, no script change.
- **B. One Cloudflare Pages project, one public Supabase pair baked at build
  time.** Production and test dashboards cannot coexist. Needs a second Pages
  project plus a build that takes the production values, or a decision to retire
  the test project.
- **C. Linking a vendor owner needs a phone that no dashboard screen sets.**
  Step 8.3 is SQL. Better: assign the owner by email, or let the vendor claim
  the account with a code you read to them.
- **D. The first admin role can only be granted with SQL** (step 6). Needs a
  screen or an invite flow.
- **E. The service area labels have no screen.** Arish and North Sinai are
  seeded; changing them is SQL.
- **F. No nightly database backup to Cloudflare R2**, which AGENTS.md requires
  from day one and the hosting notes call the first thing that breaks on the
  free plan. A scheduled `pg_dump` upload to R2 is enough.
- **G. The app carries one Firebase project's config in the repo**
  (`app/lib/firebase_options.dart`, `app/android/app/google-services.json`,
  `app/ios/Runner/GoogleService-Info.plist`). A separate production Firebase
  project means new files there and a new `FCM_SERVICE_ACCOUNT_JSON` for
  `send-push`. Reusing the current Firebase project avoids this.
- **H. Dashboard sign-in is email and password** while AGENTS.md rule 6 says
  sign-in is Google or Apple only. That rule is written for the app; decide
  whether staff email and password is acceptable, and say so in AGENTS.md so
  the next reader is not surprised.
