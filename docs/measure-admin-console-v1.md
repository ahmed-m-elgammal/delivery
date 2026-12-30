# The admin console as it is today: what each job costs, and what breaks first

Measured at commit `0dae29e` on `main` (merge of PR #907), 31 December 2026.

This file counts things that are in the code. No screen was redesigned and no query was
changed. Where a number is a count of taps or screens it comes from the route table and the
component that draws the button. Where a number is a timing it is quoted from the repo's own
budget file (`supabase/perf/budgets.sql`) and the seed it runs on, not from a database I
measured myself.

Two facts frame everything below:

- The console has **20 destinations** for an admin (`web/src/components/ui/nav-model.ts`,
  `ADMIN_NAV`) and 9 for a shop. Four of the twenty get a bottom tab on a phone; the other
  sixteen are behind the drawer.
- The performance numbers in this repo were taken on a seed of **40,000 orders over 111 days,
  about 360 orders a day** (`supabase/perf/seed_2_history.sql`). Ten thousand orders a day is
  **27 times** that rate, and a year at that rate is 3.65 million orders against the seed's
  40,000, so anything that grows with the number of orders has 90 times the rows to walk.

---

## 1. Ten jobs, counted

Taps are counted from the console already open, so the first tap is the sidebar (or the
bottom tab). "Screens" is how many different destinations the job touches.

| # | The job | Where it happens today | Screens | Taps | What the taps are |
|---|---|---|---|---|---|
| 1 | Approve a price change a shop sent | `/admin/approvals/` | 1 | 3 | Approvals, Review on the row, Approve |
| 2 | Approve a whole section repriced (say 20 items) | `/admin/approvals/` | 1 | 60 | 20 separate decisions of 3 taps. There is no approve-all, and the database keeps one pending row per item (see `useBulkPrices.ts`, comment at the top) |
| 3 | Add a shop | `/admin/vendors/` | 1 | 3 plus typing 5 fields | Vendors, Add, Create. The login is made in the same sheet. The shop is a draft, so making it orderable adds: Manage, Activate |
| 4 | Fix a wrong item (a price, a name, a photo) | not possible for an admin | 2 or more | 3 if you wait for the shop, 4 and a second sign-in if you do not | The admin has no item screen. Either the shop sends the edit and the admin approves it (job 1), or the admin opens Manage, Reset owner password, signs in as the shop and edits there |
| 5 | Find one order by number or phone | `/admin/orders/` | 1 | 2 | Orders, type, Enter. The search covers the order number, the customer's name and the phone |
| 5b | Find one order by the shop it came from | nothing does this | 0 | not possible | The database can filter orders by shop (`p_vendor`, migration 0136) and by customer and rider, but the screen never sends those three. Searching a shop's name matches nothing, because the search does not look at the shop |
| 6 | Cancel an order | `/admin/orders/` or `/admin/board/` | 1 | 4 | the card's "..." menu, Cancel, type a reason, Confirm |
| 7 | Put a rider on an order | same | 1 | 4 | "..." menu, Assign, pick the rider. Picking is the confirm |
| 8 | Settle a rider | `/admin/settlements/` | 1 | 5 | Settlements, Settle on the row, amount (there is an "all" button), method, Settle. One rider at a time, one shift at a time |
| 9 | Decide a rider's request to join | `/admin/riders/` | 1 | 2 | Riders, Approve or Reject in the row |
| 10 | Record a refused part | `/admin/refusals/` | 1 | 5 | Refusals, type the order code and Find, choose the part, choose the reason, Save |

Three more that matter as much:

| The job | Where | Screens | Taps | What it costs |
|---|---|---|---|---|
| Look up a customer | `/admin/customers/` | 1 | 2 plus paging | Customers, type, Search. Fifty to a page |
| See what today looks like | `/admin/overview/` | 1 | 1 | One tap, but it is a day-by-day table of orders, sales and income with a CSV download. It does not say what is waiting for someone |
| Change a shop's opening hours | not in the admin console | 0 | not possible | Hours exist only on the shop's own dashboard (`/hours/`), so the admin does it by resetting the shop's password and signing in as them |

What is missing at the level of the console itself, and shows up in the table above:

- There is **no single search box**. Order number, phone, customer name, shop, rider and
  admin are each searched from a different screen, and three of those six cannot be searched
  at all.
- There is **no screen that answers "what needs me now"**. The overview counts; the approvals
  queue is its own island; the refusals list, the stuck list and the rider requests are three
  more islands. Nothing joins them, so an admin finds work by visiting the screens.
- There are **no bulk actions anywhere in the admin console** (`grep -ri bulk web/src` finds
  only the shop-side price sheet and the menu import). Every approval, settlement and
  cancellation is one row at a time.

---

## 2. The read behind each list

Every list is one database function (an RPC) except the approvals queue and the audit trail,
which read tables directly. "Paged" means the server returns a page and a cursor, so the
screen never holds the whole list.

| Screen | What it reads | Where it lives | Paged | Index behind it | Filters run |
|---|---|---|---|---|---|
| Orders list | `admin_orders_page`, `admin_orders_search`, `admin_held_orders` | 0053, 0136, 0201 | yes, keyset cursor, 20 to 50 a page | `orders_placed_idx`, `orders_status_placed_idx` (0110), `order_parts_vendor_order_idx`, `order_parts_rider_order_idx` (0136), `orders_order_no_key` (0134) | on the server. The total is counted only on the first page |
| Live board | `admin_open_orders` | 0053 | no, capped at 500 | the same two orders indexes | server |
| Shops list | `admin_vendors_list` | 0316 | **no.** The whole list in one payload | subqueries hit `vendor_branches(vendor_id)`, `vendor_staff(vendor_id)`, `item_edits(vendor_id)` | **in the browser** (`filterVendors`, `useAdminVendors.ts`) |
| Approvals queue | `item_edits` and `category_edits` read directly, `status = 'pending'` | tables, not a function | **no.** No limit, no cursor | `item_edits_vendor_idx`, and a partial unique index that allows one pending row per item (0052). Nothing on `(status, submitted_at)` | in the browser (`matchesApprovalQuery`, `filterApprovals`) |
| Audit trail | `audit_feed`, a view over `audit_log` and `settings_history` | 0146, 0241 | yes, offset paging, 50 a page, **exact count on every page** | `audit_log` has a primary key on `id` and **nothing on `at`** | server, except the "who" box, which first searches `users` with a leading-wildcard match |
| Customers | `admin_customers` | 0066, 0092 | yes, limit and offset | **no index on `users` at all** | server |
| Riders | `admin_riders_list` | 0184 | **no** | `ledger_entries(account_type, account_id, created_at)` for the balance of each rider | server, but the balance is computed once per rider |
| Settlements | `admin_settlement_accounts` | 0324 | **no** | the same ledger index; a group-by over the whole ledger for shops | server |
| Refusals | `admin_refusals_list` | 0215 | yes, keyset, 50 | none | server |
| Stuck, dispatch, timing, revenue, growth | `admin_stuck_orders`, `admin_dispatch_gaps`, `admin_ops_timing`, `admin_revenue`, `admin_vendor_margin`, `admin_customer_trend` | 0069, 0129, 0135, 0177 | no | none | server |
| Shop side: live orders | `vendor_board` plus a Realtime feed | 0050 | no, the open board | `order_parts_branch_status_idx` | server |
| Shop side: history | `vendor_order_history` | 0058 | **no.** One day, no limit | `order_parts_branch_status_idx` | server |
| Shop side: menu | `vendor_menu_page` | 0052 | yes, 8 at a time, keyset | none | server |

The orders list is the one list that was built for growth: keyset paging, an index for the
unfiltered walk and one for a status tab, and a total counted only when a filter is on. It is
also the list the repo's own budget watches, at 83.1 ms mean on the 40,000-order seed
(`supabase/perf/budgets.sql`, "admin orders search").

---

## 3. What breaks first at 500 shops and 10,000 orders a day

In order. The first four are the ones that will be felt.

**1. The audit trail page.** `audit_log` (0011) has a primary key on `id` and no index on `at`.
The page reads a view that unions `audit_log` with `settings_history`, orders by `at`
descending, and asks PostgREST for an exact count on every page
(`supabase-audit-repository.ts`, `count: 'exact'`). So every page load sorts the entire trail
and counts the entire trail. The trail grows with every admin action, every rider decision,
every settlement and every announcement, and also with the order-level actions that write to
it. At 10,000 orders a day this is the table that grows fastest while being the slowest to
read, and it is the screen you open when something has gone wrong. Two indexes and a count
that only runs on the first page would fix it; nothing else on the list is that cheap to fix.

**2. The overview, and every period report built the same way.** `admin_overview` (0193) walks
every order in the period and, for each one, runs three more queries: the shop discount, the
promo cost, and whether a platform rider carries it. A seven-day view is 70,000 orders at
10,000 a day, so 210,000 extra queries in one page load, 27 times today's work. `admin_revenue`,
`admin_vendor_margin` and `admin_customer_trend` are written the same way. The evidence is the
shape of the function, not a measurement: the budget file does not time the overview at all.

**3. The approvals queue.** It is the screen an admin opens most, and it is the only list with
no limit: every pending item edit, with its shop, its item and all of that item's sizes, in
one response. One repriced section of fifty dishes is fifty rows, each carrying a full item.
There is no index on `(status, submitted_at)`, so the queue is a scan and a sort of
`item_edits` every time, and the browser then sorts both tables together by hand. At 500 shops
the queue stops being a queue and becomes a list you scroll.

**4. Settlements for shops.** The shop side of `admin_settlement_accounts` (0324) groups the
whole ledger by account on every load. The ledger grows one or two rows per order part, so at
10,000 orders a day it is the fastest growing table in the system after orders themselves, and
this screen reads all of it to show 500 balances. The rider side of the same function has
already been through this twice: 13.5 ms as first written, 151.9 ms once a per-row call was
added, 125.3 ms against a 55 ms budget, and back to 13.5 ms after 0324 made it read each
shift's figures once instead of once per rider (the numbers are in that migration's header and
in the budget file's table). The lesson is in that history: a per-row call is what turns a list
into a slow list.

**5. The riders screen.** `admin_riders_list` (0184) calls `money_balance` once per rider, and
that function sums the rider's ledger rows. The index makes each call cheap, but the number of
calls is the number of riders, and every call touches a table that grows with orders. Fine at
30 riders, felt at 300.

**6. The shops screen at 500 shops.** The list itself is fine: three indexed subqueries per row
and 500 rows is a small payload. What grows is the "today" block: it groups today's orders by
shop and, for every order, calls `kpi_order_cancelled` twice, once for the served count and
once for the cancelled count (0316, 0151). At 10,000 orders a day that is 20,000 function
calls per page view of the most-used screen, to read two columns that are already on the row
being grouped. Cheap to fix, and it will be the first thing anyone notices getting slower.

**7. The customer search.** `admin_customers` (0066) searches name and phone with a
leading-wildcard match, and `users` has no index beyond its primary key on `id` (0002, and no
migration adds one). It is a scan of every customer on every search, and the same unindexed
search runs behind the audit screen's "who" box. At a few thousand customers this is a second;
the fix is an index, and possibly a trigram index.

**What is fine, and should not be in the plan.**

- The orders list and its search. Keyset paging, the right indexes, a total only when a filter
  is set. It is the model the rest should copy.
- The live board, the stuck list and the dispatch gaps. They read only the orders still in
  flight, so their size is how many orders are open at once, not how many exist. That number
  grows with riders and shops, not with a year of history.
- The shop's own menu screen (8 items a page) and the shop's live board.
- The refusals list (keyset paging, 50 a page).
- The database's own guard on who can read what: every admin function checks the admin role
  itself (`is_admin()`), and row level security backs the two tables the console reads
  directly.

---

## 4. Where the console and the shop dashboard do the same work twice

The two dashboards share a look and a nav model (`components/ui/nav-model.ts` holds both
menus, `AdminShell` and `AppShell` sit on the same components), so a screen that serves both
is a change to feature code, not a rewrite. The duplication is underneath that.

| The same job | Admin side | Shop side | Size, lines of code |
|---|---|---|---|
| One order, drawn as a card | `features/admin-orders/presentation/components/OrderCard.tsx` (277) | `features/orders/presentation/components/OrderCard.tsx` (288) | 565, two components, two CSS modules |
| The live board of open orders | `features/admin-board/` (806, its own `BoardCard`) | `features/orders/` board view | the admin has a **third** card renderer for its own board |
| The order card, built in the database | `admin_order_json` (0053) | `vendor_board`, `vendor_board_card` (0050) | two functions assembling the same order from the same tables into two shapes |
| The order list and its filters | `features/admin-orders/` (2,692) | `features/orders/` (2,623) | 5,315 lines for one job, two answers |
| A price or a name changed on an item | `features/menu-approvals/` (1,239, approve or reject) | `features/menu-board/` (4,808) plus `menu/` (1,277), `menu-import/` (1,026), `menu-photo-import/` (597) | the admin sees the change, the shop makes it, in two sets of forms over one item model |
| A promo | `features/admin-promos/` (1,499) and `admin-offers/` (806) | `features/promos/` (877) | two forms, two lists, one table |
| Money owed and paid | `features/admin-settlements/` (1,556) | `features/payouts/` (570) | two statements of the same ledger |
| Hours | nothing | `features/hours/` (1,383) | the admin can set a branch's pin (0235) but not its hours |
| Settings | `features/settings/` with `useAdminSettings` and `useVendorSettings` in one directory (1,104) | the same directory | **this is the model that works**: one screen, two hooks, one set of components |

The pattern is clear enough to plan against. The screens that already serve both (settings,
the map, the UI kit, the nav) are the ones where the two hooks differ and the components do
not. The screens that are doubled are the ones where the **database shape** differs first:
`admin_order_json` and `vendor_board` return different JSON for the same order, so the two
cards cannot be merged until one shape is chosen.

The sharpest case is the menu. A shop edits its own items and a price change waits for the
admin (`submit_item_edit` then `approve_item_edit`, 0032). That is one item model with two
screens and a queue between them, and it is where the admin's most frequent job (approve) and
the shop's most frequent job (change a price) meet. Any plan that unifies the two dashboards
has to decide whether that queue stays.

---

## 5. What would make a bulk action unsafe today

There are no bulk actions in the admin console, so nothing there is unsafe yet. The unsafe
shape already exists on the shop side, and it is the shape a bulk action would inherit.

**The one bulk path sends one call per row, with no transaction.** "Prices" on the shop's menu
screen (`useBulkPrices.ts`) collects a section's new prices and then sends them in a `for`
loop, one `submit_item_edit` per item, catching each failure and carrying on. Fifty repriced
dishes is fifty separate transactions. If the twentieth fails, nineteen are queued and thirty
are not, and the screen reports "sent 19, failed" and moves on. There is no rollback, no single
call that takes the list, and no way to see afterwards which half landed without opening each
item.

**Approvals are per row by construction.** The database keeps one pending row per item, not one
per shop, so "approve this shop's new menu" is not one decision even if the screen offered a
button for it. A bulk approve would either have to accept N separate decisions with N audit
consequences, or add a call that takes a list, which does not exist.

**Approvals leave no entry in the audit trail.** `approve_item_edit` and `reject_item_edit`
(0032) record `reviewed_by` and `reviewed_at` on the edit row and nothing else. The audit
screen's families (`auditFamilies.ts`) list no approval action, so the trail an admin uses to
answer "who changed this" does not cover the most frequent change in the system. Today that is
a gap of one row at a time. A bulk approve on top of it would be a mass change with no trail at
all, which is exactly the case the audit screen exists for.

**What is already safe, for contrast.** Announcements are the one bulk action done properly:
the screen asks for the reach first (`announcement_reach`), shows the audience, and the send is
a single call that can be called back (`cancel_announcement`), and both ends write an audit row
(`announcement_send`, `announcement_cancel`). Settlements are one account at a time but each is
one function call in one transaction with its own audit row (0145). Cancelling an order writes
one event per open part and an audit row, and cannot be undone from the console.

---

## 6. What I could not measure

- **Timings on 500 shops and 10,000 orders a day.** No database was available to me. The
  timings quoted are the repo's own, on a 40,000-order seed, and the rest is read off the shape
  of each function. The two conclusions I would most want a real run behind are the overview's
  per-order subqueries and the settlements group-by over the whole ledger.
- **What the admin actually does most.** This file says what the screens make cheap and
  expensive, not what gets used. The usage numbers live in the admin's own habits, and the only
  trace in the repo is the audit trail, which does not record approvals (section 5).
- **The phone layout at these list sizes.** The admin has four tabs on a phone and sixteen
  destinations in a drawer, and the tables become card stacks below 768 px. I did not open the
  screens, so I can say how many taps a job takes and not how it feels on a phone.
