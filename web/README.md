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

## Fixtures, not a backend

`src/features/orders/data/` and `src/features/auth/data/` are fixture
implementations of the repository interfaces. The live board opens a mock
"Realtime" stream: one snapshot, then a new order arrives a few seconds later
so the alert treatment can be reviewed. `docs/dashboard-realtime.md` records
how the Supabase implementation plugs in and which limits shape it.

## Checks

`npm run typecheck` and `npm run build` must pass. The dashboard has no CI job
yet: it needs its own workflow (typecheck, build, and the repo's 350-line and
secret checks), which is proposed to Ali before it is added.

## Open decisions for Ali

- Sign-in method: the app rule is Google or Apple only; this build shows email
  and password for a shared restaurant tablet.
- The wireframe shows English with an Arabic mirror; this build is Arabic-first
  with an English switch.
