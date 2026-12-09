# e2e: the dashboards driven for real, the apps at the API layer

Two Playwright specs on the Supabase test project. They exist so a break in the
order lifecycle or in a setting that changes behaviour turns a merge red.

## What is really driven, and what is not

| Surface | How it is reached here | Honest label |
| --- | --- | --- |
| Vendor dashboard (web/, `/`) | Playwright drives the real screens: the login form, the live board, the accept and ready buttons | **UI** |
| Admin dashboard (web/, `/admin/*`) | Playwright drives the real screens: login, the orders list and its search, the settlements screen, the settings screen | **UI** |
| Customer app (Flutter) | `place_order` and the reads the app makes, over HTTP with the customer's own token | **API** |
| Rider app (Flutter) | `admin_assign_rider` and `rider_order_action`, over HTTP | **API** |

Why the apps are not driven: `app/` builds for Android and iOS only, so there is
no browser build of it; there is no emulator in this pipeline; and sign-in in
the app is Google or Apple only (`AGENTS.md` rule 6), so an automated run could
not get past the login screen without a test-only sign-in path in the product.
None of that is worked around here. A step labelled **API** is not app coverage,
and a green run must never be reported as one.

## The specs

- `tests/ordering-spine.spec.ts`: the customer places a cash delivery order
  (API), it appears on the vendor board and the vendor accepts it and marks it
  ready (UI), the rider takes it and delivers it (API), the admin finds it on the
  orders screen (UI) and the settlements screen shows the balance the ledger
  holds for that vendor and that rider (UI against the ledger, read over the API).
- `tests/money-multi-vendor.spec.ts`: the cart quotes a three-vendor delivery
  fee (API), the fee is recomputed here from the settings and the legs the
  server returned and must match, the admin switches the fee formula on the
  settings screen and the quote must move to the other formula (UI then API),
  the formula goes back, the order is placed and the fee and total charged must
  be the fee and total the cart showed, and the ledger must take the commission
  off the fee and pay each vendor its own food total.
- `tests/settings-cancel-window.spec.ts`: the admin changes the customer cancel
  window on the settings screen and saves (UI), the screen reads it back (UI),
  the server holds it and gives the next order that window (API), and then the
  value goes back and the window goes back with it.

Fixtures come from `tools/seed_order_e2e.sh` (customer, vendor, admin and rider
logins, the vendor's address and fee settings), `tools/seed_demo_menus.sh` (the
vendor and its menu) and `tools/seed_ui_e2e_vendors.sh` (six extra kitchens,
marked `is_test` so no customer ever lists them, all on one point so the
multi-vendor fee is the formula and nothing else, and each one a member of the
e2e vendor login so one token can accept a cart of three). The workflow removes the
rows it wrote and fails if anything is left behind.

## Running it

```
cd e2e
npm ci
npx playwright install --with-deps chromium
UI_E2E_BASE_URL=http://127.0.0.1:3210 npx playwright test
```

The run needs `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `SUPABASE_PROJECT_REF`,
`CYCLE_TEST_OK=yes` and the four `E2E_*` logins from the seed. It refuses to run
without the guard: it writes orders, so it is the test project or nothing.

## Limits, in the order they matter

1. No customer-app and no rider-app screen is driven. Their legs are API.
2. The money check compares the settlements screen with the ledger table. It
   does not check the ledger against a second, independent source.
3. One order at a time, one worker, no retries: a shared test project, and a
   retry would hide a flaky pass.
4. English only (`?lang=en`). Arabic and the right-to-left layout are covered by
   the dashboard's own tests, not by these specs.
5. A real browser build of this commit is served from `out/`; the deployed
   dashboard at `marketak-dashboard.pages.dev` is not what is tested here, so a
   stale deploy cannot make this suite green or red.
