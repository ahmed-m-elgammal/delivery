# web

Vendor and admin dashboards: one Next.js app (docs/tech-stack-v1.1.md), static
export for Cloudflare Pages, Arabic and English with RTL, brand tokens from
`docs/design/tokens.json`.

## Run it

    cd web
    npm install
    npm run dev        # http://localhost:3000
    npm run build      # static export into web/out
    npm run typecheck  # tsc --noEmit

The vendor area is the root route (`/`), the vendor login is `/login/`. Both
pages take `?lang=ar` or `?lang=en`; Arabic is the default and the layout
mirrors for RTL.

## Where things live

- `src/app/` - routes and the root layout.
- `src/components/ui/` - shared components (button, pill, toggle, field,
  avatar, empty state, shell, icons). Screens never rebuild these.
- `src/features/<feature>/` - `domain/` (types, repository interfaces),
  `data/` (fixture implementations), `presentation/` (one hook per screen plus
  the components that render it). Same split as the Flutter modules.
- `src/i18n/` - Arabic and English dictionaries and the locale provider.
  Every user-visible string lives there (AGENTS.md rule 2).
- `src/theme/` - `tokens.css` (spacing, radius, type, layout, motion) and
  `colors.generated.css`, written by `scripts/build-tokens.mjs` from
  `docs/design/tokens.json`. Re-run the script after changing the token file.
- `src/lib/format.ts` - the only place numbers, money and times become text.

## The admin area

Everything Ali uses is under `/admin/` (`src/app/admin/`), one route per screen,
each rendering a `src/features/admin-*` folder in the same `domain` / `data` /
`presentation` split: overview, live board, orders, vendors, menu approvals,
riders, cash settlement, customers, promos, offers, analytics, growth, dispatch,
stuck orders, ops, audit log, settings and admins. `docs/admin-dashboard-v1.md`
lists what each one reads and writes, and which order states each action is
allowed on.

The shell (`src/features/admin-shell/`) owns the session and the top bar. There
is no client-side admin gate: a session without the admin role still renders the
screen, and every read and write behind it answers `not_admin`, which the screen
words (the admins screen says "This screen is for admins").

Every write that touches money, order status, dispatch, roles or settings is an
`rpc()` call to a server function in `supabase/migrations/`, and every one of
those checks `is_admin()` itself, so the browser's copy of the rule is only there
to keep a button from being offered. The one exception is the offers pop-up
table, which an admin session writes directly under its own RLS policies.

## Where the data comes from

Each feature's `data/` folder holds the repository implementations behind one
interface in `domain/`: the Supabase one the dashboards use, and a fixture (or
empty) one for a build with no backend. The composition root, `data/index.ts`,
picks the Supabase implementation whenever `NEXT_PUBLIC_SUPABASE_URL` and
`NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` are baked in at build time, and the
fixture one otherwise. That fallback is the demo build: it is the only place the
"Demo data" pill shows on its own, and the orders fixtures open a mock
"Realtime" stream (one snapshot, then a new order a few seconds later) so the
alert treatment can be reviewed. `docs/dashboard-realtime.md` records how the
Supabase implementation plugs in and which limits shape it.

Screens that still read a fixture on purpose pass `fixture` to `AppShell`, which
shows the pill; no vendor screen does that today, because orders, history,
promos, the menu, hours, payouts, insights and the branch all read the
database, and no admin screen does either: every `admin-*` feature has a
Supabase implementation, and the fixture is only what a build with no Supabase
values falls back to.

## Checks

`npm run typecheck`, `npm test` and `npm run build` must pass. CI runs them on
every pull request and every push to main that touches anything outside `docs/`
and `*.md` (`.github/workflows/ci.yml`), and a change to
`docs/design/tokens.json` counts, because that file generates this directory's
`src/theme/tokens.css` and `src/theme/colors.generated.css`.

The `web` job installs with `npm ci` and then runs, in order: the token and
hardcoded-text gate (`tools/check_web_tokens.sh`), the i18n key parity check
(`scripts/check-i18n.mjs`), `npm run typecheck` (src and tests), `npm test`
(`node --test "tests/*.test.ts"`, no test framework), and the static export
build with the public Supabase values.

The `checks` job runs the repo rules over the whole tree, this directory
included: the 350-line cap on hand-written source (`tools/check_file_size.sh`,
now covering `web/**/*.mjs` and `web/**/*.mts` too) and the secret scan
(`tools/check_secrets.sh`).

`web-deploy.yml` builds the same export and publishes it to Cloudflare Pages:
production on a push to main, a preview URL for a pull request. A run without
the Supabase secrets fails instead of publishing the demo build, and the demo
build (`workflow_dispatch` with `demo_build` ticked) only ever reaches the
`demo-preview` alias. Both workflows also refuse to publish an export that does
not contain the Supabase URL they built it for.

## What the deployed site refuses

`public/_headers` and `public/robots.txt` ship inside the export, so the
production deployment and every preview carry them: no framing, no MIME
sniffing, HSTS, a permissions policy that leaves geolocation to the map pin
picker, `X-Robots-Tag: noindex`, and a robots file that disallows everything.
The root layout adds `<meta name="robots" content="noindex, nofollow">` as the
third signal. `web-deploy.yml` reads the headers and robots.txt back off the
deployment it just made, and `tests/hardening.test.ts` checks the files
ourselves.

There is no Content-Security-Policy beyond `frame-ancestors`: a full one has to
be proved against a real build first, because the export carries inline scripts
and the map builds worker URLs at runtime.

Preview deployments are public unless the Pages project has an access policy.
Cloudflare only offers that as a per-project dashboard switch, Settings >
General > Enable access policy (it covers preview deployments and not the
`*.pages.dev` production address), so it cannot be set from this repository.
Until it is switched on, a preview URL is readable by anyone who guesses the
branch name.

## Decisions behind this build

Both questions this file used to leave open for Ali have been answered.

- Sign-in is email and password for the vendor dashboard. The Google-or-Apple
  rule was written for the customer and rider app and does not apply here: a
  shared restaurant tablet signs in with an email and a password, and the field
  asks for an email, not a phone number.
- The build is Arabic-first with an English switch and a full right-to-left
  mirror. The wireframe is drawn in English and every label comes from both
  translation files.
