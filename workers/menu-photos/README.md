# Marketak menu photo gateway (`workers/menu-photos`)

A vendor photographs a printed menu on the dashboard. The dashboard is a static
site, so it cannot hold the menu worker's secret or an R2 key. This worker sits
between them and publishes nothing.

| Route | Who | What |
|---|---|---|
| `POST /photos` | a signed-in vendor (`Authorization: Bearer <Supabase access token>`), body is the image (`image/jpeg`, `png`, `webp`, up to 2 MB) | stores the photo in R2, asks the menu worker for a draft, answers `{photo_key, published:false, draft}` |
| `GET /photos/<photo_key>` | the owning vendor, or an admin | the stored photo |

The caller is checked on their own token against Supabase: `auth/v1/user`, then
their `vendor_staff` rows. No restaurant, or two restaurants, is a `403`. Photos
live at `menus/<vendor id>/<uuid>.<ext>` and the bucket is private.

The draft is the menu worker's `/extract` answer unchanged (`workers/menu-ai`).
It goes to the import screen, the vendor fixes it, it is queued as pending
`item_edits` rows (migration 0031) and an admin approves it (0032). Only then
does it reach the live menu. If the draft fails, the stored photo is deleted.

## Names

| Thing | Name |
|---|---|
| R2 bucket | `marketak-menu-photos` |
| R2 binding | `MENU_PHOTOS` |
| Service binding to the menu worker | `MENU_AI` (worker `marketak-menu-ai`) |
| Worker secret (optional) | `INTERNAL_SHARED_SECRET`. Optional because the `MENU_AI` service binding is the only way into the menu worker, which has no public address. Sent as `x-internal-secret` only when set; if the menu worker also holds one, set the same value here. |
| Vars | `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `ALLOWED_ORIGIN` |
| Repo secrets used by deploy | `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`, `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` (and `WORKER_INTERNAL_SECRET`, optional) |
| Optional repo variable | `DASHBOARD_ORIGIN` (limits browsers to the dashboard's address; empty allows any origin, which is safe because every route needs the bearer token and nothing uses cookies) |

Creating the bucket needs the token permission **Workers R2 Storage: Edit**.
The worker's address is `https://marketak-menu-photos.<account subdomain>.workers.dev`; `tools/cf_worker_url.sh` derives it in CI and the dashboard build picks it up, nobody pastes it.
Deploy runs from `main` only (`.github/workflows/menu-photos.yml`); pull
requests run typecheck and tests.

Run the tests: `npm ci && npm test`.

## Why any origin is allowed for now

`ALLOWED_ORIGIN` is empty on purpose, which answers any origin. This is not an
oversight. Every route needs the caller's Supabase bearer token and nothing
uses cookies, so another site's page can do nothing it could not already do
with the token. The dashboard has no deployed address yet. Once it has one, set
the repo variable `DASHBOARD_ORIGIN` to it (no trailing slash) so the gateway
only answers that origin, and remove this section.
