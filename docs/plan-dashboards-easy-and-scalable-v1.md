# Dashboards, easier and more scalable: the admin console half

Written 31 December 2026 against `main` at `0dae29e`, by reading the code in `web/`.
Nothing here is built: no migration, no screen, no merge, nothing on main. This is a plan
for Ali's word, the way this repo works.

It covers the **admin console only**. The vendor dashboard has its own plan and its own
two agents; where the two meet, this file says so and does not decide for it.

Six directions were given as ideas, not decisions. Each one below is confirmed, killed or
reshaped with the code that settles it. Then the order of work, what it costs, and where
each proposed screen breaks in Arabic or on a phone.

---

# The short version

- **Two of the six are already built** in part, and repeating them as new work would be
  wrong: the orders list already searches the order number, the customer's name and the
  phone, and the vendor already sets a whole week of hours in one save. What is missing
  is narrower than it sounds: the **shop name** in that search, and a way to reach the
  search from anywhere but the orders list.
- **The needs-me queue is the real one.** Nothing on the console answers "what is waiting
  for me" in one place: the overview is money only, and eight different queues live behind
  eight screens that each count their own rows.
- **Bulk approve is real, but it is not a checkbox table.** The vendor's own bulk price
  sheet can send fifty pending rows at once (`PricesSheet.tsx` says so), and the admin
  clears them one sheet at a time.
- **Shared tables between the two dashboards is mostly not a thing that exists to share.**
  The shared `Table` is used by 24 admin files and no vendor file. The vendor dashboard is
  a board of cards, a menu board and a history list, not tables.
- **The smallest useful first step is two days**: four counts that already have their own
  reads, put on the overview, each one opening the screen that already lists those rows.

---

# What the console is today, in the numbers I checked

| Thing | Count | Where |
| --- | --- | --- |
| Admin destinations in the sidebar | 20, in five groups | `components/ui/nav-model.ts` (`ADMIN_NAV`, `ADMIN_NAV_GROUPS`) |
| Admin route files | 21 (the 20 plus sign-in) | `app/admin/*/page.tsx` |
| Feature folders | 37 | `web/src/features/` |
| Lines of TypeScript in features | 44,070 | `find features -name '*.ts*' \| xargs wc -l` |
| Shared components | 27 | `components/ui/*.tsx` |
| Translation files | 110, of which 53 are Arabic | `i18n/`, `i18n/index.tsx` |
| Test files | 207 | `web/tests/` |
| Admin server functions | 71, every one named `admin_*` | `supabase/migrations/` |

Two properties of this codebase shape everything below, so they are worth stating:

1. **A figure that opens a list has to be checkable against that list.** It is written into
   `supabase/migrations/0136_admin_orders_search_units.sql`, and `components/ui/admin-links.ts`
   exists so a tile's number and the rows it opens come from one filter. Any new count must
   obey it or it is a new lie.
2. **Filters already live in the address bar on the orders list, and nowhere else.** That
   one fact decides how cheap saved views are, and where they are not possible yet.

---

# The six directions, one at a time

## 1. One screen that answers what needs me now

**Verdict: confirmed, and it is the most valuable of the six. Reshaped: it is a row of
counts on the overview, not a new screen.**

What exists today: nothing aggregates. `/admin/` (`features/admin-overview/`) is money:
sales, fees, income, orders placed, the split, the last days. The things that wait for him
are spread over eight readers, and each screen counts its own rows:

| What waits | Read today | Count available? |
| --- | --- | --- |
| Menu and price edits | `features/menu-approvals/data/menu-approvals-repository.ts`, two direct table reads (`item_edits`, catalog edits) | No, the screen counts in the browser (`presentation/approval-rows.ts`, `countKinds`) |
| Orders waiting on a confirmation call | `admin_held_orders`, used for one tile on dispatch (`features/admin-ops/data/supabase-ops-repository.ts`) | Yes, one row deep |
| Parts stuck past their step | `admin_stuck_orders`, screen `/admin/stuck/` | No, the screen counts rows |
| Riders waiting for a decision | `admin_riders_list` returns `counts.requested` (`RidersView.tsx`) | Yes, in the list answer |
| Vendor promos waiting | `admin_vendor_promos` | No |
| Shops still in draft | `admin_vendors_list`, status filter | No |
| Cash owed to riders and vendors | `admin_settlement_accounts` | No |
| A customer's refusal debt | `admin_customers` | No |

Why not a new screen: the console already has 20 destinations and a phone that shows four
of them as bottom tabs (`ADMIN_PRIMARY_KEYS`). A 21st destination is one more place to
look, which is the problem being solved. Why not an alert inbox either: the earlier plan
(`docs/plan-admin-console-v2.md`, Step 3) proposes one, and it is the right thing at the
point where something has to ring. A queue of counts is the smaller thing that pays first,
and it does not need a notification permission to be useful.

What it takes: a count per source, each predicate copied from the screen that owns it, and
a tile row at the top of `/admin/`. The tiles are the four that already have a read
(`held`, `stuck`, `riders requested`, `pending edits`); the other four need one new read.

## 2. One search across order number, phone and shop name

**Verdict: half built. Two of the three are done, in the right place, and nobody knows it.
The missing third is the shop name.**

What exists:

- `features/admin-orders/domain/orders-search.ts` matches the query against the order code,
  the customer's name and the phone. It even strips a pasted `#` so `#MK-000123` matches.
- The server does the same in `admin_orders_search`, first in `0071`, rewritten in `0134`
  to look the number up on `orders.order_no` instead of scanning, then in `0136` which adds
  `p_customer`, `p_vendor`, `p_rider` and `p_rider_open` plus a total on the first page.
- The address bar carries the filter: `features/admin-orders/presentation/orders-url.ts`
  reads `from`, `to`, `fulfilment`, `q`, `status`, `held`, and `components/ui/admin-links.ts`
  writes those links from other screens.

So the shop name is the only hole in the search itself, and the vendor filter already
exists in SQL with no screen sending it. The gap is a resolve: a name typed in has to
become a vendor id. Two days, not a project.

What is genuinely missing is reach: the search only exists on `/admin/orders/`. From the
overview, a customer row or a settlement you cannot search at all.

## 3. Bulk actions

**Verdict: one is already built, one is blocked on a decision, and one is real.**

- **A week of hours in one go: built.** `features/hours/presentation/components/HoursWeekCard.tsx`
  edits all seven days on one screen and `useHoursEditor.ts` saves the week in one call.
  Drop it from the list.
- **Change prices across a shop: blocked, and not by size.** No `admin_*` function writes
  an item. The console creates a shop, edits its name and type, suspends it, and approves
  the shop's own edits. That is the whole list. This is decision 2 in
  `docs/plan-admin-console-v2.md` and it is Ali's rule to change, not a build to schedule.
- **Approve a whole menu: real, and the queue is the bottleneck today.** The vendor's bulk
  price sheet sends up to a section at once (`features/menu-board/presentation/components/PricesSheet.tsx`:
  "a section of fifty repriced dishes is fifty pending rows that an admin still approves
  one at a time"). On the admin side each row opens a sheet and is approved one at a time
  (`features/menu-approvals/presentation/components/ApprovalsView.tsx`).

The constraint on the third is the screen's own rule, written at the top of
`ApprovalsView.tsx`: "a row never carries a filled button: the sheet's approve is the one
primary action on the screen". A checkbox column with an approve button would break it, and
it would break something real: an edit whose options cannot be resolved disables approve
(`open.optionsProblem`), so a batch would either fail on one bad row or approve it blind.
The shape that respects both: **clear a shop's batch**, where the rows the guard blocks are
named and left behind rather than approved.

## 4. The same tables and filters in both dashboards

**Verdict: half true, and the half that is false matters. Replaced with "one list pattern,
adopted screen by screen".**

What exists: `components/ui/FilterBar.tsx` and `components/ui/filter-bar-model.ts` are
shared, and are used by exactly two screens, the admin orders list and the vendor order
history. `components/ui/Table.tsx` is used by 24 files, all of them admin, and by no vendor
screen. The vendor dashboard is a board of cards (`OrdersBoardView.tsx`), a drag and drop
menu board (`features/menu-board/`), and a history list of cards.

So there is not a table on the vendor side to share. Forcing one in would be a regression:
a phone at a counter is a board of cards for a reason. What is genuinely shareable is the
pattern the admin orders list already has and the vendor history does not: filters in the
address bar, the shared filter bar, and the shared table where a table is right.

The vendor history proves the gap: `features/orders/presentation/useOrderHistory.ts` holds
`status`, `kind` and `query` in component state, so a filter cannot be linked, bookmarked
or restored. That is the same work as saved views, and it is the reason direction 5 cannot
ship on the vendor side before this.

## 5. Saved views

**Verdict: confirmed, cheap on the orders list, impossible on the vendor history until
direction 4 is done.**

On `/admin/orders/` the filter is already a URL (`orders-url.ts`), so a saved view is a
name for a URL and a list of names. No new query, no new column in the orders path.

Where it gets decided: **whose view is it.** The console has precedent for both. Per
browser is what `features/session/data/acting-store.ts` and
`features/menu-board/domain/draftColumns.ts` do with `localStorage`. Per admin means a row
and a read, and it is the right answer for a console where the morning filter differs by
person and a dispatcher will be hired eventually. It also keeps a shared tablet from
carrying one person's view to the next.

Two rules the build must carry: the view name is stored and looked up by id, never put in
the URL as text, so a link sent to an English reader does not arrive carrying Arabic; and a
saved view is a filter, not a permission, so it can never hide a row the admin could
otherwise see without saying so on the bar.

## 6. A single today screen for the vendor

**Verdict: not this plan.** It is the vendor half, and its two agents own it. Two admin
dependencies worth naming so the two plans do not collide: the queue's "a shop that has not
accepted" and "a shop paused" counts read the same fields the vendor today screen would
show, and the vendor's bulk price sheet is what creates the fifty-row batches that
direction 3 has to clear.

---

# The order of work

Costs are working days of build, assuming this repo's usual: one branch, tests, both
languages, a phone check. They are not calendar days.

| # | Step | Days | Why here |
| --- | --- | --- | --- |
| 1 | **The attention row on `/admin/`**, four counts that already have a read: held orders, stuck parts, riders requested, pending menu edits. Each tile opens the screen that already lists those rows. | 2 | Smallest useful first step: it answers the question that made him ask, with no new screen and no new SQL. |
| 2 | **One counts function** for all eight sources, so the overview stops making five round trips, and the other four tiles land: promos, draft shops, settlements, customer debt. | 2 | The overview has no cache layer; five reads on load is the honest cost of step 1 and this is how it is paid. |
| 3 | **Shop name in the orders search**, in the demo matcher and in the SQL, and let the orders list read the `vendor`, `customer` and `rider` filters it already accepts. | 1.5 | Closes the one real hole in a search that is otherwise done, and makes every future "open the orders for this shop" link possible. |
| 4 | **Clear a shop's pending batch** on `/admin/approvals/`, blocked rows named and left behind. Needs Ali's word (decision 1). | 3 | Turns the vendor's bulk path into a bulk path on the admin side. |
| 5 | **Saved views** for the orders list, stored per admin. | 2 | Cheap because the filter is already a URL. |
| 6 | **One search box** over orders, customers, shops and riders, opening the filtered list rather than a new detail screen. | 4 | Last of the search work, because it is the one that needs the other three to be trustworthy. |
| 7 | **The list pattern on the vendor history**: filters into the address bar, then the same saved views. Depends on the vendor plan. | 2 | The vendor half of direction 4. |

**16.5 days** in total, and the first two are the ones I would do this week: they are four
days together, they need no decision from Ali, and they change what he sees when he opens
the console.

---

# What it costs

**What gets thrown away: nothing.** No screen is replaced and no function is rewritten.
The cost is the opposite one, and it is real: a second way to see the same rows. The rule
that keeps it from spreading is the one `admin-links.ts` already follows: a count opens the
screen that owns the rows, and no tile grows a list of its own.

**What has to be reworked later:**

- **The global search will be a scan until it is not.** `0134` rewrote the order number
  branch precisely so a search would not scan every order. A shop name typed into the same
  box has no such index: it is a join to the shop's name and an `ilike`. At 40 to 100
  orders a day that is fine for a year. At 300 a day it needs a trigram index or a stored
  search column, and that is a migration plus a backfill, not a tweak. Step 6 should say so
  on the screen's own line rather than pretend.
- **Bulk approve fights two rules**: one pending row per item (the `PricesSheet` comment
  spells it out), and the options guard that disables approve. A batch has to skip and name
  the blocked rows. If it is built as "approve all", it will approve something broken once,
  and that once is a price a customer paid.
- **If Ali later lets an admin edit a shop's menu** (`docs/plan-admin-console-v2.md`,
  decision 2), the batch screen must not quietly become that editor. Keep "clear what the
  shop sent" and "write a price myself" as two jobs, or the audit trail stops saying who
  decided.

**What depends on the vendor dashboard plan:** the vendor today screen (direction 6), the
vendor's bulk price sheet that creates the batches step 4 clears, and the vendor history's
address-bar state that step 7 needs before saved views can exist on that side. None of the
seven admin steps blocks on the vendor work; two of them get cheaper if it lands first.

---

# Arabic, English and the phone, screen by screen

Both languages and the phone are part of each screen, not a pass at the end. These are the
places where each proposal breaks, from the code that is there now.

**The attention row (steps 1 and 2).** The admin shell turns into phone chrome below 768
(`ADMIN_COMPACT_AT` in `nav-model.ts`) with four bottom tabs and a drawer of sixteen. The
queue must live on the overview, not as a fifth tab: the four tabs are a fixed design, and
a fifth is a 320px row of five labels in Arabic. In RTL the row reverses, so the most
urgent tile goes first in the DOM, not first from the left. Every number goes through
`lib/format.ts`, which is the only place a number becomes text in this console; a tile that
prints its own count will show Western digits in an Arabic screen.

**Shop name in the search (step 3).** Arabic shop names next to `MK-000123` in one result
list need `components/ui/BidiText.tsx`, which exists for exactly this. Without it an Arabic
name beside a Latin code renders in the wrong order and reads as a different shop.

**The one search box (step 6).** Not in `AdminTopBar.tsx` on a phone: that bar already holds
the title, the screen's own action, the language toggle and the account menu, and a search
field there collapses the title at 360px. It belongs in the page, or in the drawer. A
keyboard shortcut is a desktop affordance only; the box has to be reachable by thumb.

**Bulk clear (step 4).** A checkbox column is the obvious build and the wrong one on a
phone: the shared `Table` already scrolls sideways below the breakpoint and fades the cut
edge (`Table.tsx`, `data-scroll="more"`). One more column pushes the shop's name off the
start edge, and in RTL it lands on the right, which is where the eye starts. Selection
should be entered from the row and carried by a sticky action bar, with no checkbox column
below 768.

**Saved views (steps 5 and 7).** The view's name is Arabic text; it is stored and looked up
by id and never written into the address bar, so a link cannot arrive carrying a name in the
wrong language. The list of views on a phone is a sheet, not a dropdown hanging off a bar
that is already full.

**Every one of them, in both languages, before merge:** a phone screenshot in Arabic and in
English. That is the review habit this repo already has, and it is the only thing that
catches the four cases above while they are still cheap.

---

# Decisions that are Ali's

1. **May an admin clear a whole batch of a shop's pending edits at once**, given the
   approvals screen's rule that the sheet's approve is the only primary action? My
   recommendation: yes, with the blocked rows named and left behind, and the sheet kept for
   anything the guard stops.
2. **Whose saved view is it**: the admin (a row, on every device) or the browser (local
   storage, like the acting store)? My recommendation: the admin.
3. **Does the one search box cover customers and riders as well as orders and shops**, and
   does a result open the filtered list or a detail screen? My recommendation: all four
   kinds, and the list, because every list can already take the filter (`0136`).
4. **Does the phone keep four tabs**, with the queue on the overview? My recommendation:
   yes, four.

None of these block steps 1 to 3.

---

# What I could not check

- **The running console.** This task had the repository, not the Supabase projects, so
  everything above is the code at `0dae29e` and not the app in front of a user. Every claim
  names a file so it can be checked.
- **How many rows are actually waiting today** in each of the eight queues. That is a read
  against production, which this task did not do.
- **Whether the sticky action bar in step 4 behaves on mobile Safari** with the keyboard
  open. It needs a device, not a plan.

---

# What I read

`AGENTS.md`, `docs/open-items.md`, `docs/plan-admin-console-v2.md`,
`docs/dashboard-realtime.md`, and in `web/src/`: `components/ui/` (`nav-model.ts`,
`admin-links.ts`, `FilterBar.tsx`, `filter-bar-model.ts`, `Table.tsx`, `AdminShell.tsx`,
`NavShell.tsx`, `BidiText.tsx`), `features/admin-orders/` (domain, data, presentation),
`features/admin-overview/`, `features/admin-ops/`, `features/admin-vendors/`,
`features/menu-approvals/`, `features/admin-customers/`, `features/admin-riders/`,
`features/admin-promos/`, `features/admin-settlements/`, `features/orders/`,
`features/menu-board/` (the bulk price path), `features/hours/`, `features/session/`,
`features/admin-shell/`, `i18n/index.tsx`, `app/admin/*/page.tsx`, `app/page.tsx`, and in
`supabase/migrations/`: `0071`, `0134`, `0136`, and the list of every `admin_*` function.
