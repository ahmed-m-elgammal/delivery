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

So the safe order is: leave the existing values alone and add a second set for
production, prefixed `SUPABASE_PROD_`, that only the production workflows read:

| Name | Kind | Read by |
| --- | --- | --- |
| `SUPABASE_PROD_PROJECT_REF` | secret | production migrate, grant admin, nightly backup |
| `SUPABASE_PROD_DB_PASSWORD` | secret | same |
| `SUPABASE_PROD_URL` | secret | production dashboard build |
| `SUPABASE_PROD_PUBLISHABLE_KEY` | secret | production dashboard build |
| `SUPABASE_PROD_DB_HOST` | variable | optional `host:port` for the above; empty means probe |

CI keeps reading the unprefixed names, so the test project stays the only
place the SQL suite runs.

## 4. Apply the migrations to production

There are 98 migration files in `supabase/migrations`, applied in filename
order. `tools/apply_migrations_supabase.sh` is the only thing that applies
them, and it keeps a ledger in `public._ci_migrations` with a fingerprint of
every file, so a re-run applies only what is new and refuses to continue if a
file changed after it was applied.

Who runs it:

- `.github/workflows/ci.yml`, job `apply-migrations`: every push to `main`,
  against the test project. This is where a migration is proved.
- `.github/workflows/db-nightly.yml`: nightly at 02:17 UTC, test project, then
  the SQL suite.
- `.github/workflows/production-migrate.yml`: production, started by hand and
  never by CI. It runs the same script with the `SUPABASE_PROD_` values and
  nothing else, so production is only ever touched on purpose.

Reading production is a separate action from changing it. Before the first
"Production migrate", and any time you want to see what production holds:

- GitHub, Actions, "DB schema audit", Run workflow, target `production`. It
  only reads. It prints a verdict line, whether the ledger table exists, which
  migration files a deploy would apply, any drifted file, and every public
  table with its row count. On a brand-new project the verdict reads "EMPTY
  DATABASE ... would apply all N migration files from scratch". If it reads
  "STOP AND LOOK", tables exist that nothing recorded: do not run "Production
  migrate" until someone has looked.
- Before it reads anything, it proves the connection refuses writes. If that
  proof fails, the run fails and says so, and nothing was read. A red run is
  never a sign that production changed.
- It needs the same two secrets as the migrate workflow, so run it after
  part 3. The first dispatch of this workflow should be target `test`, to see
  a populated result once.

To put a migration on production:

1. Merge the migration to `main` and let CI prove it on the test project.
2. Run "DB schema audit" with target `production` and read the verdict.
3. GitHub, Actions, "Production migrate", Run workflow.
4. Read the run. It refuses to start when the production secrets are empty, and
   refuses when they hold the test project's reference. It applies only what
   the production ledger does not have, then prints how many migrations the
   ledger holds and the newest one.

The SQL suite never runs against production: the workflow applies migrations
and reports the count, nothing else. If a file changed after it was applied,
the script stops before applying anything and names the file, and the fix is a
new migration, not an edit to the old one.

## 5. Auth settings

In the Supabase dashboard, Authentication:

1. URL Configuration: Site URL is the production dashboard address
   (`https://marketak-dashboard-prod.pages.dev`, or your own domain once you add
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
2. GitHub, Actions, "Grant admin", Run workflow, and type the same email. It
   refuses when no login has that address, is harmless to run twice, and prints
   the role row it ended with. That workflow is how a role is granted without
   opening the SQL editor (`.github/workflows/grant-admin.yml`).
3. Sign in at `https://<dashboard>/login/` and check you land on `/admin/`.
   A signed-in non-admin is sent to the vendor area instead
   (`web/src/features/auth/presentation/components/SessionGate.tsx`).

Every later admin is made the same way: create the login, then run the
workflow with their email.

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
   password, confirmed. Dashboards sign in with email and password, and the
   email is all the link needs: nothing has to be typed into the database.
3. Back on `/admin/vendors/`: type the owner's email, press Link owner, then
   Activate. Activation refuses a vendor with no owner login or no open branch
   (`vendor:needs_staff_and_branch`, `supabase/migrations/0055_admin_vendor_management.sql`).
   "No login found with that email" means the account in step 2 does not exist
   yet, or its address is spelled differently.
4. The owner signs in at `https://<dashboard>/login/` and sets the branch up:
   `/branch/` for the pin on the map, the address and the prep time, `/hours/`
   for opening hours. The delivery fee and the range are computed from that
   pin, so nothing orders correctly until it is set.
5. The owner builds the menu at `/menu/`, or imports a sheet there. Either way
   the rows are queued, not live: AGENTS.md says vendor menu and price edits go
   live only after admin approval. You approve them at `/admin/approvals/`,
   which creates the category, the item and its prices
   (`approve_item_edit`, `supabase/migrations/0032_approve_item_edit.sql`).
6. Optional, both harmless to skip for the first order: the vendor's promos and
   the menu photo import.

   Promos: `/promos/` lists the codes the branch runs, where each stands with
   Marketak's approval, and how many orders used each one. The switch is the
   vendor's half of the approval. Turning a draft on submits it
   (`vendor_set_promo_active`, migration 0141) and it waits as pending; only you
   can approve it, and the vendor's call cannot write `active`. Turning a live
   code off puts it back to draft and drops the approval, so it needs a second
   approval to come back. An ended code cannot be submitted at all.

   A vendor makes a code with "New code" on `/promos/`. It is saved as a draft
   (`vendor_create_promo`, migration 0143), shows up in your promo queue as
   pending, and only you can approve it. The vendor's own call never writes
   `active`, and the create call itself refuses a delivery or free-delivery
   shape.

   A vendor code is products-only. One that also takes something off delivery is
   refused at approval and at create: settlement only charges a platform-funded
   promo, so a live vendor delivery code would leave that order short by the
   discount. Pricing scopes it too (0144): a vendor row's delivery half only
   counts when the whole cart is that vendor's, so a row that reached the table
   some other way cannot take another vendor's fee either. Platform codes are
   unchanged. Until we decide how a vendor-funded delivery discount is booked,
   the form and the queue both refuse one with "products only".

   Menu photos: `/menu/photo/` reads a photographed menu into the same approval
   queue as a sheet import, once the photo gateway is deployed.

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

There are two builds, side by side, and neither disturbs the other:

| Workflow | Pages project | Supabase project | When |
| --- | --- | --- | --- |
| `web-deploy.yml` | `marketak-dashboard` | test | every push to `main` touching `web/` |
| `web-deploy-production.yml` | `marketak-dashboard-prod` | production | Run workflow by hand, or a push to `main` once you set the variable below |

Production steps:

1. Add the secrets `SUPABASE_PROD_URL` and `SUPABASE_PROD_PUBLISHABLE_KEY`
   (part 3). Without them the production build refuses to run, because a build
   with no Supabase values is the demo sign-in.
2. Leave the repository variable `PRODUCTION_DEPLOY_ON_MAIN` unset while you
   try things. Set it to `true` when you want a push to `main` to update
   production too.
3. Actions, "web deploy production", Run workflow. The run prints the address
   it published, `https://marketak-dashboard-prod.pages.dev`, and proves three
   pages answer before it calls itself done.
4. That address is what you put in the Supabase site URL (part 5) and what you
   and the vendors open.

The menu photo gateway allows one dashboard address at a time
(`DASHBOARD_ORIGIN`, default `https://marketak-dashboard.pages.dev`). Leave the
variable `MENU_PHOTOS_PROD_URL` empty until you point the gateway at the
production address by setting `DASHBOARD_ORIGIN` and re-running the menu photos
workflow; until then photo import stays on the test dashboard.

Your own domain is optional: Pages, the project, Custom domains.

## 11. Rollback

- Dashboards: Cloudflare Pages, the project, Deployments, pick the last good
  one, Rollback. A minute, no code.
- Settings: `/admin/settings/` keeps every change with the old and new value in
  its history tab. Set the value back there.
- Database: migrations are forward-only. There are no down files, and the
  ledger never re-applies a recorded name, so the way back from a bad
  migration is a new migration that reverses it, merged and applied like any
  other. If a migration destroyed data, the only way back is the nightly dump
  below: Supabase Free has no automatic backups of its own.

### The nightly backup

`.github/workflows/db-backup.yml` dumps the production database every night at
01:43 UTC, before the nightly migration run, and puts it in the Cloudflare R2
bucket `marketak-backups` as `db/marketak-<date and time>.dump.gz`. It proves
itself twice: the dump has to be bigger than a floor, and the object is read
back from R2 and its sha256 compared with the local file. A run that is green
means there is a copy in R2 that matches.

To restore: create a Supabase project with the same extensions (PostGIS is the
one the schema needs), then

```
pg_restore --no-owner --no-privileges --dbname "<connection string>" marketak-<date>.dump
```

The dump is gzipped, so unzip it first. Then point the app and the dashboards at
that project by re-running "Production migrate" (it will find the ledger
already filled and apply nothing) and rebuilding the dashboards.

Each dump is a few MB, so the free 10 GB of R2 holds years of them. Nothing
deletes old dumps yet; check the bucket if R2 ever warns about size.

Start one by hand with Actions, "DB backup", Run workflow, and look for the
summary line that says the object was read back and matched.
- App: a store build cannot be pulled back. Ship a fixed build; Shorebird can
  send a patch without a store review.

## 12. What still needs code

- ~~A. No production migration path.~~ Done: `.github/workflows/production-migrate.yml`
  applies to production with its own secrets, started by hand (part 4).
- ~~B. One Cloudflare Pages project, one public Supabase pair baked at build
  time.~~ Done: `web-deploy-production.yml` builds against production into its
  own Pages project, and the test dashboard is untouched (part 10).
- ~~C. Linking a vendor owner needs a phone that no dashboard screen sets.~~
  Done: the owner is linked by the email their login was created with
  (`admin_assign_vendor_staff_by_email`, migration 0077), so step 8 needs no
  SQL.
- ~~D. The first admin role can only be granted with SQL.~~ Done: "Grant admin"
  in Actions takes an email and grants the role on production
  (`.github/workflows/grant-admin.yml`, step 6). A screen inside the dashboard
  would still be nicer than a workflow run.
- **E. The service area labels have no screen.** Arish and North Sinai are
  seeded; changing them is SQL.
- ~~F. No nightly database backup to Cloudflare R2.~~ Done:
  `.github/workflows/db-backup.yml` dumps production nightly, uploads it, and
  reads it back to prove it (part 11). Nothing prunes old dumps yet.
- **G. The app carries one Firebase project's config in the repo**
  (`app/lib/firebase_options.dart`, `app/android/app/google-services.json`,
  `app/ios/Runner/GoogleService-Info.plist`). A separate production Firebase
  project means new files there and a new `FCM_SERVICE_ACCOUNT_JSON` for
  `send-push`. Reusing the current Firebase project avoids this.
- **H. Dashboard sign-in is email and password** while AGENTS.md rule 6 says
  sign-in is Google or Apple only. That rule is written for the app; decide
  whether staff email and password is acceptable, and say so in AGENTS.md so
  the next reader is not surprised.
- ~~I. A vendor cannot create a promo code.~~ Done: "New code" on `/promos/`
  writes a draft through `vendor_create_promo` (migration 0143), which runs the
  same checks as the admin function and refuses a status from the client; the
  admin queue then approves it (0142). A code is vendor-wide rather than per
  branch (0009 has no branch column), so the branch on the screen only decides
  which vendor is asking, and a code is products-only (part 8 says why).
  `promos` has no minimum-order column, so the screen no longer shows a
  minimum-order line.
