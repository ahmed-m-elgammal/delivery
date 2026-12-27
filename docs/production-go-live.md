# Production go-live

For Ali. Plain steps to put the dashboards and the app on a real Supabase
project and start using them. First written on 4 Dec 2026. Corrected on 10 Dec
2026 after the staff onboarding path was checked end to end on the test project;
part 6 said something that is not true, and the app release lane (part 13) was
missing. Every step names the screen, workflow or file it was checked against.

Two rules for this document: it names secrets and variables but never holds
their values, and nothing here is pasted into chat, a PR or an issue.

Read part 0 first: it says who does each part. Part 12 lists what the repo
cannot do yet, and **item J is decided** (Ali, 15 Dec 2026: email and password
is a supported provider, shipped by `0191_profile_row_on_every_sign_in.sql`),
so parts 6 and 8 work once that migration is on the project.

## 0. Who does what

Two lanes. A step in Ali's lane needs his account, his payment or his decision;
nobody else can do it. Everything in the team lane lives in the repo, and a
workflow or a migration does the work.

**Only Ali**

| Step | Where | Part |
| --- | --- | --- |
| Create the production Supabase project, read its keys | supabase.com | 1, 2 |
| Put the secrets and variables in GitHub | repo, Settings, Secrets and variables, Actions | 3 |
| Auth providers, site URL, redirect list | Supabase dashboard, Authentication | 5 |
| Google OAuth client (web and Android), Firebase project | Google Cloud and Firebase consoles | 5, 12 G |
| Cloudflare: API token, account id, R2 bucket | Cloudflare dashboard | 3, 11 |
| Shorebird: account and token | Shorebird console | 3, 13 |
| Play Console: the app, the upload, the closed test, the production application | Play Console | 13 |
| The 12 testers, opted in for 14 days | Play Console, closed testing | 13 |
| A mailbox behind the privacy address | wherever his mail is | 13 |
| Apple Developer Program, if iOS ships | developer.apple.com | 14 |

**The team**

| Step | Where | Part |
| --- | --- | --- |
| Migrations, and their proof on the test project | `.github/workflows/ci.yml`, `db-nightly.yml` | 4 |
| "Production migrate", once Ali says go | `.github/workflows/production-migrate.yml` | 4 |
| The read-only checks before and after | "DB schema audit", "Supabase verify" | 4, 5 |
| The dashboards build and deploy | `web-deploy.yml`, `web-deploy-production.yml` | 10 |
| The nightly backup, and the restore drill | `.github/workflows/db-backup.yml` | 11 |
| Business settings | `/admin/settings/` | 7 |
| The first vendor, its branch, its menu approval | `/admin/vendors/`, `/admin/approvals/` | 8 |
| The first admin account, once item J is decided and shipped | Authentication plus "Grant admin" | 6 |

## 1. Create the production Supabase project [Ali]

1. Sign in at supabase.com, then New project.
2. Name it `marketak-production`, keep the organisation you already use, and
   choose the region closest to Egypt from the list Supabase shows. Our
   connection helper already tries the Middle East (`me-central-1`) and
   Frankfurt (`eu-central-1`) poolers first, so either is a good pick
   (`tools/supabase_conn.sh`).
3. Let Supabase generate the database password and save it in your password
   manager now. It is shown once.
4. Wait until the project says it is healthy.

## 2. Collect the five values [Ali]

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

## 3. Put the values in GitHub [Ali]

Repo, Settings, Secrets and variables, Actions. Add each one as a **secret**
unless the table says variable.

### The test project's names stay as they are

| Name | Kind | Read by |
| --- | --- | --- |
| `SUPABASE_URL` | secret | web build, app build, menu photo gateway, verify |
| `SUPABASE_PUBLISHABLE_KEY` | secret | web build, app build, verify |
| `SUPABASE_PROJECT_REF` | secret | migrations, function deploy, verify, seed scripts |
| `SUPABASE_DB_PASSWORD` | secret | migrations, function deploy, seed scripts |
| `SUPABASE_ACCESS_TOKEN` | secret | function deploy, verify, seed scripts |
| `CLOUDFLARE_API_TOKEN` | secret | dashboards deploy, workers, map tiles, R2 backup |
| `CLOUDFLARE_ACCOUNT_ID` | secret | same |
| `FCM_SERVICE_ACCOUNT_JSON` | secret | push function (`send-push`) |
| `SUPABASE_DB_HOST` | variable | migrations: `host:port` of the pooler; leave empty to let the script probe |
| `GOOGLE_WEB_CLIENT_ID` | variable | app build, Google sign-in |
| `MAP_TILES_URL`, `MAP_ASSETS_URL` | variable | web build; copy them from the map tiles workflow summary |
| `MENU_PHOTOS_URL` | variable | web build; copy it from the menu photos workflow summary |
| `DASHBOARD_ORIGIN` | variable | menu photo gateway: the dashboard address it answers |
| `ALI_USER_ID`, `ALI_PHONE`, `ALI_EMAIL` | variable | `seed-demo-menus.yml` only, the demo menus on the test project |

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

### The app and release keys

These are already set and signed builds depend on them. They are listed here
because the first version of this document left them out, and a production
release needs every one of them in place before the build runs.

| Name | Kind | Read by |
| --- | --- | --- |
| `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | secret | `android-aab.yml`, `android-apk.yml`, `shorebird-release-android.yml`, `signing-fingerprint.yml` |
| `SHOREBIRD_TOKEN` | secret | the Shorebird release and patch workflows |
| `WORKER_INTERNAL_SECRET` | secret | the workers' deploy and the menu photo gateway |
| `APPSTORE_CONNECT_KEY_ID`, `APPSTORE_CONNECT_ISSUER_ID`, `APPSTORE_CONNECT_KEY_P8_BASE64`, `IOS_CERTIFICATE_BASE64`, `IOS_CERTIFICATE_PASSWORD`, `IOS_KEYCHAIN_PASSWORD`, `IOS_PROVISION_PROFILE_BASE64` | secret | the iOS release lane (part 14) |
| `IOS_RELEASE_ENABLED` | variable | the iOS release lane; unset means it does not run |
| `PRODUCTION_DEPLOY_ON_MAIN` | variable | production dashboard deploy; leave unset until you want a push to `main` to publish (part 10) |
| `MENU_PHOTOS_PROD_URL` | variable | the production dashboard's photo import; leave empty until the gateway points at production (part 10) |

The four Android values are the `8B:66` upload keystore, which is the
certificate Play pins. `docs/signing/upload-key.md` says how to rebuild them
from the vault, and how to check the fingerprint before a release.

## 4. Apply the migrations to production [team runs, Ali says go]

Every migration is a file in `supabase/migrations`, applied in filename order
(159 of them on 10 Dec 2026; the number grows, the rule does not).
`tools/apply_migrations_supabase.sh` is the only thing that applies them, and
it keeps a ledger in `public._ci_migrations` with a fingerprint of every file,
so a re-run applies only what is new and refuses to continue if a file changed
after it was applied.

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

## 5. Auth settings [Ali]

In the Supabase dashboard, Authentication:

1. URL Configuration: Site URL is the production dashboard address
   (`https://marketak-dashboard-prod.pages.dev`, or your own domain once you add
   one). Add `https://<dashboard>/reset-password/` to the redirect list, or
   the "forgot password" mail lands on the wrong page.
2. Providers, Email: on. This is how staff sign in to the dashboards
   (email and password, `web/src/features/auth/data/supabase-auth.ts`). Turn
   email confirmation on, and leave new sign-ups as they are: staff accounts are
   created by you (part 6), and a stranger signing up gets a login that can do
   nothing.
3. Providers, Google: on, with the client id and secret from the Google Cloud
   console, and the authorised redirect URI
   `https://<ref>.supabase.co/auth/v1/callback`. Add the app's own deep link to
   the redirect allow list too, `com.jaylak.mobile://login-callback/`: without
   it the app's Google sign-in comes back to a page Supabase refuses
   (`docs/decisions-log.md`, the mobile auth row). The same web client id goes
   into the repo variable `GOOGLE_WEB_CLIENT_ID`.
4. Providers, Apple: on, with the Services ID as the client id, the Team ID,
   the Key ID and the `.p8` key. The Services ID is created under the app's
   primary App ID `com.jaylak.mobile`, which needs the Sign in with Apple
   capability before a Services ID can exist at all, and the Services ID's
   return URL in the Apple developer portal must be
   `https://<ref>.supabase.co/auth/v1/callback`. While this switch is off the
   app's Apple button opens a browser page that answers 400 "provider is not
   enabled", the deep link never comes back, and the app refuses the attempt
   before it opens the page (see the Apple row in `docs/decisions-log.md`).
   Nothing in the repo can turn it on.
5. The app's Google sign-in is native only when the Android OAuth client
   matches both the package name and the SHA-1 of the certificate the
   **installed** app is signed with. There are two certificates, not one:

   - the `8B:66` upload key (part 3), which is what `android-apk.yml` and the
     Shorebird builds sign with, so a CI APK works with its SHA-1 registered;
   - the **Play App Signing** certificate, which is what a customer's install
     from Play actually carries. Play re-signs every upload, so the `8B:66`
     fingerprint is not the one a Play install has, and a client registered
     only against it fails for every real customer while working on a test
     device with a sideloaded APK.

   Add the Play SHA-1 (Play Console, Test and release, Setup, App signing) to
   the same Android OAuth client, and make sure that client lives in the Cloud
   project that owns the web client id, not in the app's Firebase project.
   Until both are right the picker refuses on every Play install and the login
   screen shows its failure line: Android does not fall back to a browser page
   (Ali, 14 Dec 2026). `docs/google-sign-in.md` has the whole flow, the ids
   and the checks.

Either provider switch can be read without the dashboard, using the
publishable key that ships in the app:

    curl -s -H "apikey: $SUPABASE_PUBLISHABLE_KEY" "$SUPABASE_URL/auth/v1/settings" | jq .external
    curl -s -o /dev/null -w '%{http_code}\n' -G "$SUPABASE_URL/auth/v1/authorize" \
      --data-urlencode "provider=apple" \
      --data-urlencode "redirect_to=com.jaylak.mobile://login-callback/" \
      -H "apikey: $SUPABASE_PUBLISHABLE_KEY"

A switched-on provider answers 302 to the provider; a switched-off one answers
400 `{"code":400,"error_code":"validation_failed","msg":"Unsupported provider:
provider is not enabled"}`.

Check it without touching anything: Actions, "Supabase verify", Run workflow.
It prints the project name, status and the auth switches, and no secrets
(`tools/verify_supabase_project.sh`).

## 6. Create the first admin account [decided 15 Dec 2026, migration 0191]

**Ali decided this on 15 Dec 2026: email and password is a supported provider**
(Signal 1797337211142), so an email login gets its `public.users` row the way
a Google one does. The migration is
`supabase/migrations/0191_profile_row_on_every_sign_in.sql`: it accepts
`email` as a provider, makes the trigger fire on the sign-in as well as on
the insert, and backfills the accounts already in this state. None of part 6
works until that migration is on the project (part 4).

**The first version of this document was wrong here, and it matters.** It said
that Authentication, Users, Add user creates the matching `public.users` row
through a trigger. It does not. The trigger in
`supabase/migrations/0039_profile.sql` returns early unless the sign-in
provider is `google` or `apple`, and an Add user login signs in with email and
password, so its provider is `email`. The row is never created, and every route
that finds a staff member by email then refuses.

Checked on the test project on 10 Dec 2026:

- `public.users` holds 12 rows and every one of them is `auth_provider =
  'google'`. The seeded logins that sign in with a password
  (`cycle-*@marketak.test`, `e2e-*@marketak.test`) are all recorded as
  `google`, because the seed writes that row by hand. That is a fixture, not a
  procedure.
- A signed-in session whose provider is neither Google nor Apple has no row,
  and the dashboard lands on "This login is not linked to a store yet"
  (`web/src/features/session/presentation/components/VendorGate.tsx`, the
  `session.noBranch` strings). Checked on the test project with an anonymous
  sign-in, which the trigger skips for the same reason it skips an email login:
  both fall outside `google` and `apple`. In the same session `save_profile`
  answers `save_profile:profile_missing` and `profile_status` reports the
  profile as incomplete.
- "Grant admin" with an address that has no `public.users` row finds nothing
  and refuses with "no login with that email yet" (`.github/workflows/grant-admin.yml`
  looks the address up in `public.users`, not in `auth.users`).
- The same missing row makes the vendor owner route answer
  `vendor:user_not_found`, which the dashboard shows as "No login found with
  that email." (`admin_assign_vendor_staff_by_email`, migration 0077).

Before 0191 that login existed with no row and nothing could grant it a role.
With 0191 applied, the steps are:

1. Authentication, Users, Add user: your email, a password, and tick the box
   that confirms the address. The migration makes the trigger write the
   matching `public.users` row for an email login, the way it already does for
   Google.
2. GitHub, Actions, "Grant admin", Run workflow, and type the same email. It
   refuses when no `public.users` row has that address, is harmless to run
   twice, and prints the role row it ended with.
3. Sign in at `https://<dashboard>/login/` and check you land on `/admin/`.
   A session without the admin role is not redirected: it renders the admin
   screens and every server call behind them answers `not_admin`, so if the
   figures and lists are empty, check the role before the data
   (`web/src/features/admin-shell/presentation/useAdminSession.ts`).

**Admins 2, 3 and 4 do not need step 2.** From `0192_admin_invite.sql` an
existing admin opens `/admin/admins/` on the dashboard, types the address and
presses Send the invite: the address gets an invite email, and the admin role is
granted at once. The browser never holds a service key. The button calls the
`invite-admin` edge function, which asks the auth server who is signed in, then
asks `user_roles` whether that person holds an approved admin role (the same
question `is_admin()` asks), and refuses everyone else with a 403 before it
creates anything. Both the button and "Grant admin" write the role through the
same function, `grant_admin()`, so there is one writer and two callers.

Step 2 above is still the way to make the **first** admin, because the button
needs an admin to press it. What is still Ali's: the first login (step 1) and one
Grant admin run (step 2), on whichever project the dashboards point at.
Every later admin is made the same way: create the login, then run the
workflow with their email.

## 7. Set the business defaults [Ali, on the dashboard]

Sign in as the admin, open `/admin/settings/`. Every business number is a row
in `settings`, editable here, and every change is kept in the history tab, which
is also where the audit page reads a settings change from. A key that is defined
and seeded but read by nothing yet is shown with its bounds and cannot be
changed, and the row says so: today that is the four `scheduled_*` lead times,
`pickup_hold_min`, `unavailable_item_cancel_min` and `eta_speed_kmh`. A value you
set on one of those would change nothing.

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

## 8. Create the first vendor [Ali, with the owner]

1. Admin, `/admin/vendors/`, New vendor: name in Arabic and English, a slug
   (lowercase letters, digits, dashes), a type (restaurant, market,
   supermarket or store) and the delivery mode. It is created as a draft with
   one branch (`admin_create_vendor`).
2. Create the owner's login: Authentication, Users, Add user, their email and a
   password, confirmed. **This only works once part 12 J is decided and
   shipped.** Until then the login has no `public.users` row, and step 3
   refuses it.
3. Back on `/admin/vendors/`: type the owner's email, press Link owner, then
   Activate. Activation refuses a vendor with no owner login or no open branch
   (`vendor:needs_staff_and_branch`, `supabase/migrations/0055_admin_vendor_management.sql`).
   "No login found with that email" means the login in step 2 does not exist,
   its address is spelled differently, or it has no `public.users` row yet.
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

## 9. Test one order [Ali on a phone, the team watching]

1. Install the app. Actions, "Android APK" gives a build signed with the same
   `8B:66` upload key as the store build, so it installs over any earlier
   `8B:66` build and native Google sign-in works. It is still not a store
   build: it updates by sideloading, not through Play. For a build that
   patches over the air, use "Shorebird release (Android)" with `artifact: apk`
   (`docs/ota-updates.md`).
2. Sign in with Google. Complete the profile: the phone number there is what
   makes the account orderable. It has nothing to do with the vendor owner's
   login, which is linked by email (part 8).
3. Save an address inside Arish, on the map.
4. Order one item from the new vendor, cash on delivery.
5. The vendor sees it on their board and accepts it. You see it on
   `/admin/board/`, and the money screens count it.
6. To take it out of the numbers, cancel it from the admin board
   (`admin_cancel_order`), or keep it and call it the first real order. Decide
   which before you start, so the first day's numbers mean something.

## 10. Publish the dashboards [team]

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

**What is live today, checked 21 Dec 2026.** `https://marketak-dashboard.pages.dev`
serves a build made against the **test** project: its bundle carries
`https://fvfmxmvfnzqfpfbztpuw.supabase.co` and nothing else. So the address that
reads as production is not production - there is no production dashboard
deployment yet, and none of the three builds in the table above publishes to a
production Supabase project until the `SUPABASE_PROD_*` values in step 1 exist.
Go-live is therefore not only a data change: it means publishing
`marketak-dashboard-prod`, then pointing the site URL (part 5) and
`DASHBOARD_ORIGIN` (below) at that address. A launch that changes the data and
leaves the dashboards where they are looks finished and is not.

## 11. Rollback and the nightly backup [team]

- Dashboards: Cloudflare Pages, the project, Deployments, pick the last good
  one, Rollback. A minute, no code.
- Settings: `/admin/settings/` keeps every change with the old and new value in
  its history tab. Set the value back there.
- Database: migrations are forward-only. There are no down files, and the
  ledger never re-applies a recorded name, so the way back from a bad
  migration is a new migration that reverses it, merged and applied like any
  other. If a migration destroyed data, the only way back is the nightly dump
  below: a Supabase Free project has no automatic backups of its own.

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
gunzip marketak-<date>.dump.gz
pg_restore --no-owner --no-privileges --dbname "<connection string>" marketak-<date>.dump
```

Then point the app and the dashboards at that project by re-running
"Production migrate" (it will find the ledger already filled and apply nothing)
and rebuilding the dashboards.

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
  Half done. The admin links the owner by the email on their `public.users` row
  (`admin_assign_vendor_staff_by_email`, migration 0077), so no SQL is needed.
  The row exists for an email and password login once J's migration is on the
  project, which is why the two were tracked together.
- ~~D. The first admin role can only be granted with SQL.~~ Done, with the same
  condition as C: "Grant admin" in Actions takes an email and grants the role
  on production (`.github/workflows/grant-admin.yml`, part 6). It grants the
  role to a `public.users` row, which J's migration now creates. The dashboard's
  own `/admin/admins/` screen does the same job once one admin exists.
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
- ~~H. Dashboard sign-in is email and password while AGENTS.md rule 6 says
  sign-in is Google or Apple only.~~ Done: J settled it as email and password for
  staff, and AGENTS.md rule 6 now says so in the rule itself, so the two do not
  read as a contradiction.
- ~~I. A vendor cannot create a promo code.~~ Done: "New code" on `/promos/`
  writes a draft through `vendor_create_promo` (migration 0143), which runs the
  same checks as the admin function and refuses a status from the client; the
  admin queue then approves it (0142). A code is vendor-wide rather than per
  branch (0009 has no branch column), so the branch on the screen only decides
  which vendor is asking, and a code is products-only (part 8 says why).
  `promos` has no minimum-order column, so the screen no longer shows a
  minimum-order line.
- ~~J. An email and password login never gets a `public.users` row, so no
  staff account can be created without SQL.~~ **Decided 15 Dec 2026** (Signal
  1797337211142): Ali wants four admin accounts created with an email address
  and a password, and no vendors yet, so email is a supported provider.
  `supabase/migrations/0191_profile_row_on_every_sign_in.sql` relaxes the
  `users.auth_provider` check to accept `email`, makes `create_user_shell` fire
  on the sign-in as well as on the insert, and backfills the accounts already
  in this state. The seed's habit of writing `auth_provider = 'google'` for a
  password login stays a fixture and is no longer a stand-in for a procedure.

  Two things are **not** built, and neither belongs in that migration:

  - **"Only an existing admin can create another admin."** Ali's rule, and it
    stands alone: there is **no email-domain rule for admins and none should be
    added**, because a check against a domain nobody controls is a hole rather
    than a lock - whoever registers that domain later owns every address that
    would pass it. The role exists (`user_roles.role = 'admin'`,
    `0002_users.sql:23`, `is_admin()` at `0017_rls.sql:15`). Two paths grant it,
    and both write through one function, `grant_admin(p_user_id, p_decided_by)`
    in `0192_admin_invite.sql`:
    - the "Grant admin" workflow (`.github/workflows/grant-admin.yml`), which
      resolves an address with `grant_admin_by_email` and runs as the project
      owner, so it accepts any address with a live `public.users` row;
    - the dashboard's `/admin/admins/` screen, through the `invite-admin` edge
      function, which checks the caller's own approved admin row before it
      creates anything and passes that caller as the decider.
    `grant_admin` is executable by the service role and the database owner and by
    nobody else: it is deliberately **not** granted to `authenticated`, so a
    browser cannot reach it even if the person is an admin. The role is also
    re-checked inside the writer at the moment of the write, and every grant
    leaves an `admin_granted` row in `audit_log`.
  - **How a vendor's login is created.** Ali described a generated password
    with an optional change on the first sign-in. The recommendation is a
    one-time invite link: no secret sits in a mailbox and the vendor sets their
    own password. Still an open question for him, and nothing is built either
    way.

## 13. Play Console and the testers [Ali]

This lane was missing from the first version of this document. Nothing here
runs from the repo except the build.

1. **The app already exists in Play Console** as `com.jaylak.mobile`. The
   certificate Play pins is the `8B:66` upload key
   (`docs/signing/upload-key.md`); a bundle signed with anything else is
   rejected at upload.
2. **Build the bundle**: Actions, "Shorebird release (Android)", Run workflow,
   `release_version` like `1.0.0+1`, `artifact: aab`. Keep the `.aab` it
   attaches, and keep the symbol files for the version.
3. **Upload it by hand**: Play Console, the app, Test and release, Testing,
   Closed testing, Create release, upload the `.aab`. Uploading from a workflow
   needs a Play service account, which does not exist yet
   (`docs/ota-updates.md`).
4. **Recruit the testers.** A personal Play account created after 13 November
   2023 has to run a closed test with at least 12 testers opted in
   continuously for 14 days before it can apply for production access
   (<https://support.google.com/googleplay/android-developer/answer/14151465>).
   Read the count and the clock off the console: Play Console, Testing, Closed
   testing, Testers, and the production access line on the Dashboard. Nobody
   has read them yet. `docs/open-items.md` used to say 10 of the 12 were opted
   in, written before Ali reported on 8 Dec that the twelfth tester opted in at
   03:45; that entry now points at the console too. A tester who opts out
   resets the 14 days.
5. **Apply for production access**: Play Console, Dashboard, once the 14 days
   are done. It asks what was tested and how.
6. **Before that application**, the store listing needs a privacy policy URL.
   The legal text lives in the app (`packages/legal/assets/legal/privacy.en.md`
   and `.ar.md`), and nothing serves it as a web page yet, so that page has to
   exist somewhere. The contact address in both files, `privacy@marketak.com`,
   has no mailbox behind it (`docs/open-items.md`): a reviewer or a user who
   writes there gets nothing. Both are Ali's to settle, and both block the
   listing, not the build.
7. Content rating, data safety and the store listing are filled in Play
   Console by hand. Internal testing first is optional and worth it: it
   delivers in seconds, while closed testing has to be opted into.

## 14. iOS [Ali, later]

The iOS lane exists (`shorebird-release-ios.yml`, the `APPSTORE_CONNECT_*`
secrets, `IOS_RELEASE_ENABLED`) and is not part of the first Android go-live.
It needs the Apple Developer Program before anything else: a distribution
certificate, an App Store Connect key, a provisioning profile, and the store
listing. `docs/mobile-release.md` has the current SDK requirements; nothing in
the repo changes for them.
