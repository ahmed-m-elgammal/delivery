# Marketak menu photo gateway (`workers/menu-photos`)

A vendor photographs a printed menu on the dashboard. The dashboard is a static
site, so it cannot hold the menu worker's secret or an R2 key. This worker sits
between them and publishes nothing.

| Route | Who | What |
|---|---|---|
| `POST /photos` | a signed-in vendor (`Authorization: Bearer <Supabase access token>`), body is the image (`image/jpeg`, `png`, `webp`, up to 2 MB) | stores the photo in R2, asks the menu worker for a draft, answers `{photo_key, published:false, draft}` |
| `POST /photos/item` | a signed-in vendor, body is the image, same types and cap; or `multipart/form-data` with `photo` and `thumb` | stores one item's own picture at `menus/<vendor id>/<uuid>.<ext>`, answers `{kind:"item", key, thumb_key}`. No draft, no model call, no neurons: the reader is for reading a printed menu, not for picturing a sandwich. The key is what the dashboard writes straight onto the item with `set_item_photo` (0195), live at once, with no admin approval. The multipart form carries the 256 px thumbnail in the same request, stored beside the photo at `<uuid>.thumb.jpg`: one upload, one day's allowance, two sizes |
| `POST /photos/thumb?key=<photo key>` | the owning vendor, body is a JPEG thumbnail | stores the thumbnail for a photo already in the bucket, at the key derived from the photo's own key. This is the backfill for photos uploaded before thumbnails existed (`tools/backfill_item_photo_thumbs.mjs`) and the repair for one that failed. No allowance: no picture is added and no model is called |
| `DELETE /photos/<photo key>` | the owning vendor | removes the photo and the thumbnail beside it, and refuses with `409 photo_in_use` while a live item still points at the key. Without it a replaced picture stays in the bucket for ever, because every upload is a new uuid |
| `GET /photos/<photo_key>` | the owning vendor, or an admin | the stored photo |
| `POST /branding?kind=logo\|cover` | a signed-in vendor, body is the image, same types and cap | stores the vendor's logo or cover at `brands/<vendor id>/<uuid>.<ext>`, answers `{kind, key}`. No draft, no approval queue, no neurons: the key is what the dashboard writes to `vendors.logo_key` or `cover_key` through `set_vendor_branding` (0189) |
| `GET /brand/<vendor>/<file>` | anybody | a stored logo or cover, the way `/menu/...` serves a menu photo |

The caller is checked on their own token against Supabase: `auth/v1/user`, then
their `vendor_staff` rows. Photos live at `menus/<vendor id>/<uuid>.<ext>`, a
vendor's logo and cover at `brands/<vendor id>/<uuid>.<ext>`, and the bucket is
private.

## The edge holds a copy, for an hour

The public read goes through Cloudflare's cache (`caches.default`), keyed on the
**object key** rather than the request, so a query string or an extra header
cannot fill the cache with one picture under a dozen names. A second customer of
the same dish is answered from the edge and the R2 path never runs.

Two lifetimes, deliberately different. The browser is given
`public, max-age=31536000, immutable`, because the key carries a fresh uuid per
upload and the bytes at a key never change. The **edge copy** is stored with
`max-age=3600`: the edge cannot be purged everywhere at once, so an hour is the
longest a stale copy can survive in a colo that did not handle the change.

`DELETE /photos/<key>` removes the object, its thumbnail, and the edge copies of
both in the colo that handled the delete (`edge_purged` in its answer says
whether anything was there to clear). Every other colo drops its copy within the
hour. A **replaced** picture is a new key, so the hour never applies to the
picture a vendor is looking at.

The fallback for a missing thumbnail (`x-photo-thumb: missing`) is **never**
stored: it exists to be replaced the moment a thumbnail is written, and a year of
a stale fallback would be the bug the fallback was meant to avoid.

## Two sizes, one upload

Every slot that shows an item photo in either app is 84 logical pixels or less:
252 device pixels at 3x in the Flutter app, 48 and 72 CSS px in the dashboard. A
1200 px picture sent to fill one is about thirteen times the bytes the screen
uses, which on a 1.5 Mbit/s connection is the difference between a menu that
fills in half a second and one that takes eleven. So the dashboard sends the full
picture and a 256 px thumbnail in one request, and this worker stores both.

The thumbnail's key is **derived**, not stored: `menus/<vendor>/<uuid>.thumb.jpg`
is the photo's key with `.thumb` before the extension, so no row in the database
learns about it and the item still points at exactly one key. A slot that wants
the small picture asks for the same address with `.thumb` before the extension;
`thumbKeyOf` in `src/config.ts` is the one place that rule lives, and the app's
`menuPhotoUrl` and the dashboard's `itemPhotoThumbUrl` follow it.

A thumbnail that has not been written yet answers with the **full picture**,
marked `x-photo-thumb: missing` and cached for five minutes, rather than a 404: a
photo uploaded before thumbnails existed still shows, it is only bigger than it
needed to be, and it heals itself once the thumbnail is written.

## Which store, and why it is never guessed

The restaurant is chosen, not inferred. A login that is staff of one store acts
for it with no header at all. A login that covers more than one names the store
in `x-vendor-id` (the dashboard sends the store it is acting for), and this
worker checks that id against the caller's own `vendor_staff` rows before
anything is stored. All three upload routes (`/photos`, `/photos/item`,
`/branding`) use the same rule, from `identify()` in `src/auth.ts`:

| The caller | Header | Answer |
|---|---|---|
| staff of one store | absent | that store, as always |
| staff of one store | another store's id | `403 not_your_vendor` |
| staff of more than one | one of their own stores | that store |
| staff of more than one | absent | `400 vendor_required`: the dashboard must ask which store |
| staff of more than one | a store they are not staff of | `403 not_your_vendor` |
| staff of no store | anything | `403 no_vendor` |

The header carries no trust: an id the caller is not staff of is refused exactly
as a stranger is, so it can only ever pick among their own stores. The older
answer to a two-store login was `403 many_vendors`, a refusal with nothing to
click: a real multi-store operator could not upload a logo, a menu page or an
item picture, and no screen offered a way out. `vendor_required` is a `400` so
the dashboard can say "choose a store" and offer the switcher.

A branch is deliberately not part of this. A store's branches share one menu and
one photo bucket, and no route here writes a branch, so the caller is identified
by store. The dashboard still picks a branch for the screens that need one; see
`web/src/features/session/data/vendor-session-repository.ts` for that gap.

Both public routes serve only a key this worker could have written itself
(`isPublicKey` in `src/config.ts`), so the two prefixes are not interchangeable:
a logo is not served by `/photos/`, and a menu photo is not served by `/brand/`.
Each object is cached for a day and carries a fresh uuid per upload, so a
replaced picture is a new address and nothing serves the old one.

The draft is the menu worker's `/extract` answer unchanged (`workers/menu-ai`).
It goes to the import screen, the vendor fixes it, it is queued as pending
`item_edits` rows (migration 0031) and an admin approves it (0032). Only then
does it reach the live menu. If the draft fails, the stored photo is deleted.

## Two pictures, two jobs

The reader above answers "what is on this printed page": item names and prices.
It is not how an item gets its picture. Each item carries its own photo, and the
vendor sets it by hand on the item, one item at a time (Ali, 15 Dec 2026, app
chat). That picture goes through `POST /photos/item`, which stores it under the
same `menus/` prefix so `menu_photo_key_of_vendor` (0168) accepts it and the app
reads it at the same `/menu/<vendor>/<file>` address, and which never calls the
model: no draft, no neurons, no quota of the reader's allowance.

The dashboard writes that key straight onto the item with `set_item_photo`
(0195), the shape `set_vendor_branding` uses for a logo, so the picture is live at
once and nothing here waits for an admin: a picture is not a price (Ali, 16 Dec
2026). The older route, a `photo_ref` in `item_edits.proposed` (0169), still
applies for anything a build from before that queued.

Its uploads are counted per account per UTC day in `item_photo_uploads` (0194),
with the ceiling in the setting `item_photos_per_day` (60 by default): a route
that writes objects can be called in a loop, and a vendor photographing a whole
menu must not spend the logo and cover allowance to do it.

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
| Repo secrets used by deploy | `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`, `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, and for `target=prod` `SUPABASE_PROD_URL`, `SUPABASE_PROD_PUBLISHABLE_KEY` (and `WORKER_INTERNAL_SECRET`, optional) |
| Optional repo variable | `DASHBOARD_ORIGIN` (overrides the pinned dashboard address `https://marketak-dashboard.pages.dev`), `PRODUCTION_DASHBOARD_ORIGIN` (overrides `https://marketak-dashboard-prod.pages.dev`) |
| Required repo variable for the production dashboard | `MENU_PHOTOS_PROD_URL`, the production worker's address |

Creating the bucket needs the token permission **Workers R2 Storage: Edit**.
The worker's address is `https://marketak-menu-photos.<account subdomain>.workers.dev`; `tools/cf_worker_url.sh` derives it in CI and the dashboard build picks it up, nobody pastes it.
The customer app takes the same address as its `MENU_PHOTO_BASE_URL` build value (docs/mobile-release.md); every lane that compiles a release passes it and refuses to build without it.
Deploy runs from `main` only (`.github/workflows/menu-photos.yml`); pull
requests run typecheck and tests.

Run the tests: `npm ci && npm test`.

## Two workers: test and production

The deploy takes a `target` input. `test` is the default and what a push to
`main` runs: it deploys `marketak-menu-photos` against the test project and the
test dashboard, exactly as it always has. `prod` deploys a second worker,
`marketak-menu-photos-prod`, against `SUPABASE_PROD_URL` and
`SUPABASE_PROD_PUBLISHABLE_KEY` with `https://marketak-dashboard-prod.pages.dev`
as its allowed origin. Both workers bind the same R2 bucket and the same
`marketak-menu-ai` service, so a photo uploaded through either is served by
both; only the origin each answers and the project each authenticates against
differ. One worker cannot serve both dashboards, because `ALLOWED_ORIGIN` is a
single address.

The production worker's address is
`https://marketak-menu-photos-prod.<account subdomain>.workers.dev`, and that is
what the repo variable `MENU_PHOTOS_PROD_URL` must hold: the production
dashboard build reads it, and the photo upload UI stays off while it is empty.
The prod deploy prints it in the run summary.

A `target=prod` run refuses to start when the production pair is empty or when
`SUPABASE_PROD_URL` holds the test project's address. It never falls back to the
test values: a worker that looked right and authenticated against the wrong
project is the one failure this deploy must not have.

## Allowed origin

`ALLOWED_ORIGIN` is pinned to the dashboard, `https://marketak-dashboard.pages.dev`
(no trailing slash), in `wrangler.toml`, and the deploy passes the same value. To
point the gateway at another address, set the repo variable `DASHBOARD_ORIGIN`;
it overrides the default. The production worker pins
`https://marketak-dashboard-prod.pages.dev` and takes `PRODUCTION_DASHBOARD_ORIGIN`
as its override. Every route still needs the caller's Supabase bearer
token and nothing uses cookies, so the origin is a second fence, not the lock.
Branch previews of the dashboard use other origins and are not answered.
