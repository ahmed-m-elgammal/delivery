# Marketak menu photo gateway (`workers/menu-photos`)

A vendor photographs a printed menu on the dashboard. The dashboard is a static
site, so it cannot hold the menu worker's secret or an R2 key. This worker sits
between them and publishes nothing.

| Route | Who | What |
|---|---|---|
| `POST /photos` | a signed-in vendor (`Authorization: Bearer <Supabase access token>`), body is the image (`image/jpeg`, `png`, `webp`, up to 2 MB) | stores the photo in R2, asks the menu worker for a draft, answers `{photo_key, published:false, draft}` |
| `GET /photos/<photo_key>` | the owning vendor, or an admin | the stored photo |
| `POST /branding?kind=logo\|cover` | a signed-in vendor, body is the image, same types and cap | stores the vendor's logo or cover at `brands/<vendor id>/<uuid>.<ext>`, answers `{kind, key}`. No draft, no approval queue, no neurons: the key is what the dashboard writes to `vendors.logo_key` or `cover_key` through `set_vendor_branding` (0189) |
| `GET /brand/<vendor>/<file>` | anybody | a stored logo or cover, the way `/menu/...` serves a menu photo |

The caller is checked on their own token against Supabase: `auth/v1/user`, then
their `vendor_staff` rows. No restaurant, or two restaurants, is a `403`. Photos
live at `menus/<vendor id>/<uuid>.<ext>`, a vendor's logo and cover at
`brands/<vendor id>/<uuid>.<ext>`, and the bucket is private.

Both public routes serve only a key this worker could have written itself
(`isPublicKey` in `src/config.ts`), so the two prefixes are not interchangeable:
a logo is not served by `/photos/`, and a menu photo is not served by `/brand/`.
Each object is cached for a day and carries a fresh uuid per upload, so a
replaced picture is a new address and nothing serves the old one.

The draft is the menu worker's `/extract` answer unchanged (`workers/menu-ai`).
It goes to the import screen, the vendor fixes it, it is queued as pending
`item_edits` rows (migration 0031) and an admin approves it (0032). Only then
does it reach the live menu. If the draft fails, the stored photo is deleted.

## The spend ledger is keyed on the signed-in user

Workers AI spend is reserved before the model is called in `menu_ai_usage`
(`supabase/migrations/0117_menu_ai_usage.sql`), and that table's account is
`auth.uid()`: the signed-in user, not the restaurant. `menu_ai_reserve` and
`menu_ai_refine` refuse any `p_account` that is not the caller's own id with
`42501`, and this gateway answers that refusal `502 budget_unavailable`.

So both routes send `caller.userId`, never `caller.vendorId`. The restaurant id
is the right key for where the photo lives (`menus/<vendor id>/...`) and for the
ownership check on `GET /photos/<photo_key>`; it is the wrong key for the ledger.
Sending it is how every upload on the test project answered `502` while each
unit test stayed green: the test's stub answered the RPC without looking at the
account. `test/gateway.test.ts` now asserts that the user id is what goes on the
wire and that the restaurant id is not, and
`supabase/tests/0117_menu_ai_usage.sql` asserts the refusal from the database's
side.

## Names

| Thing | Name |
|---|---|
| R2 bucket | `marketak-menu-photos` |
| R2 binding | `MENU_PHOTOS` |
| Service binding to the menu worker | `MENU_AI` (worker `marketak-menu-ai`) |
| Worker secret (optional) | `INTERNAL_SHARED_SECRET`. Optional because the `MENU_AI` service binding is the only way into the menu worker, which has no public address. Sent as `x-internal-secret` only when set; if the menu worker also holds one, set the same value here. |
| Vars | `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `ALLOWED_ORIGIN` |
| Repo secrets used by deploy | `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`, `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` (and `WORKER_INTERNAL_SECRET`, optional) |
| Optional repo variable | `DASHBOARD_ORIGIN` (overrides the pinned dashboard address `https://marketak-dashboard.pages.dev`) |

Creating the bucket needs the token permission **Workers R2 Storage: Edit**.
The worker's address is `https://marketak-menu-photos.<account subdomain>.workers.dev`; `tools/cf_worker_url.sh` derives it in CI and the dashboard build picks it up, nobody pastes it.
The customer app takes the same address as its `MENU_PHOTO_BASE_URL` build value (docs/mobile-release.md); every lane that compiles a release passes it and refuses to build without it.
Deploy runs from `main` only (`.github/workflows/menu-photos.yml`); pull
requests run typecheck and tests.

Run the tests: `npm ci && npm test`.

## Allowed origin

`ALLOWED_ORIGIN` is pinned to the dashboard, `https://marketak-dashboard.pages.dev`
(no trailing slash), in `wrangler.toml`, and the deploy passes the same value. To
point the gateway at another address, set the repo variable `DASHBOARD_ORIGIN`;
it overrides the default. Every route still needs the caller's Supabase bearer
token and nothing uses cookies, so the origin is a second fence, not the lock.
Branch previews of the dashboard use other origins and are not answered.
