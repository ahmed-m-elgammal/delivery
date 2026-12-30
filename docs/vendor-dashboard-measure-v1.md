# The vendor dashboard today: what a shop actually does, measured

Measured from the code at commit `0dae29e` (main), 31 Dec 2026, for the dashboards
plan. Scope: the vendor area of `web/` — the root route `/` (live orders) plus
`/menu`, `/menu/photo`, `/menu/import` and `/hours`. No code was changed and
nothing was run against a database: every number here is a count read out of the
source, not a timing.

**How a tap is counted.** One pointer or touch action on a control the dashboard
draws. Typing, scrolling and the operating system's file picker are not taps and
are named separately. **A screen** is a route or an overlay the shop has to get
through. The starting point is a signed-in shop sitting on the live orders board
(the root route), on a phone, where the bottom tabs are Orders, Menu, Hours and
Payouts (`src/components/ui/nav-model.ts:39`).

---

## The headline: the sold-out switch has no screen

A dish that runs out mid-shift cannot be marked sold out from the vendor
dashboard. There is no control for it anywhere in `web/src/features`.

The plumbing is all there and nothing calls it:

- `set_item_availability(p_item_id, p_available)` exists since `0052`, and `0207`
  records Ali's 16 Dec decision that it goes live with no admin approval.
- The repository method exists: `menu-repository.ts:237`.
- A test calls it: `web/tests/menuRepository.test.ts:55`.
- The strings exist: `menu.stockFailed` (`src/i18n/en-menu.ts:9`),
  `quick.savedStock` (`:15`), `quick.savedPrices` (`:16`), `menu.pricePending`
  (`:11`).
- No component in `web/src` calls `setAvailability`, and the item sheet's
  proposal builder cannot express availability at all (`itemSheet.ts`,
  `sheetEdit`: name, preparation, variant prices and weight only).

The leftovers line up with a screen that was removed: `/menu/edit` used to be a
price list with a quick save, and since 24 Dec it only redirects to the grid
(`src/app/menu/edit/page.tsx`). The grid that replaced it kept prices and lost
the stock switch.

Consequence for the plan: one of the two writes a shop is allowed to make live is
currently impossible, so "mark something out of stock" is not a screen to
improve — it is a control to put back.

---

## 1. The six things a shop does most often

| Task | Taps | Screens | Does the change go live? |
|---|---|---|---|
| Set up a menu — photo of the printed menu | 5 + file picker | 4 | No: admin approves row by row |
| Set up a menu — spreadsheet | 5 + file picker | 3 routes, 4 states | No: admin approves row by row |
| Set up a menu — one item at a time | 3 per item | 1 + 1 sheet | No: admin approves |
| Change a price — bulk price sheet | 4 | 1 + 1 sheet | No: admin approves, one row per item |
| Change a price — one item | 4 | 1 + 1 sheet | No: admin approves |
| Add an item photo | 3 + file picker | 1 + 1 sheet | **Yes, at once** |
| Mark something out of stock | — | — | Not possible (above) |
| Set opening hours — one day | 6 | 1 | Yes |
| Set opening hours — the whole week | 30 | 1 | Yes |
| Accept an order | 1 | 1 | Yes |
| Refuse an order | 1 | 1 | Yes, with no confirmation and no reason |

### Set up a menu

**Photo of a printed menu** (`menuPhotoImport` is on when
`NEXT_PUBLIC_MENU_PHOTOS_URL` is configured — `src/lib/flags.ts`): Menu tab (1)
→ the "Import ⌄" trigger on the menu board (2) → "a photo of a menu" in that
dropdown (3) → "Choose photo" (4) → pick the file → the reader answers, the
review screen lists what it read → "Import N items" (5). Correcting a row is
typing; removing a row the reader got wrong is one tap each.
`MenuActionsBar.tsx:45,52-56`, `PhotoImportView.tsx:125,148`.

**Spreadsheet:** Menu tab (1) → "Import ⌄" (2) → "a spreadsheet" (3) → choose or
paste → "Check" (4) → "Send N for approval" (5). `ImportView.tsx:115,160`.

**One item at a time:** Menu tab (1) → "Add item" at the end of the columns (2)
→ fill the two names, the price and the column → "Add item" (3).
`MenuGridView.tsx:118`, `GridAddSheets.tsx:119`.

All three paths end in the same queue: nothing a shop adds reaches the menu until
an admin approves it, one row per item.

### Change a price

**Bulk:** Menu tab (1) → "Prices" (2) → tap the item's field (3) → type →
"Send the price changes" (4). `MenuActionsBar.tsx:45`,
`PricesSheet.tsx:70`. The sheet opens on every one-price item **already loaded on
the board**, prefilled, so the taps do not grow with the number of items — but it
only lists items with exactly one size (`useBulkPrices.ts:31`), so anything sold
in sizes has to go through its card.

**One item:** tap the card (2) → tap the price field (3) → type → "Send for
approval" (4). `ItemSheet.tsx:150`.

Either way the change is one pending row per item, and an item with a change
already waiting cannot be asked for again (`board.ts`, `canDrag`;
`itemSheet.ts` header).

### Add an item photo

Menu tab (1) → find the item — tapping the search field to type is one tap, or
scroll — → tap the card (2) → "Add photo" / "Replace" (3) → pick the file → the
dashboard shrinks it, uploads it, asks the worker whether it landed, then writes
the key. Live immediately, no approval. `ItemPhotoField.tsx`, `useItemPhoto.ts`.

This is the cheapest write in the dashboard and the only one that is live without
an admin — 3 taps plus a picker.

### Set opening hours

Hours tab (1) → for each day: the opening select (2) and its option (3), the
closing select (4) and its option (5) → then "Save changes" (6), which sits in a
bar at the bottom of the page, below the day table **and** the closures card, so
on a phone it is reached by scrolling. One day is 6 taps; a week of new hours is
1 + 7×4 + 1 = 30. `HoursWeekCard.tsx:51,69`, `HoursView.tsx:119`.

Pausing new orders, which is the adjacent everyday action, is 1 tap (a chip on
the same screen).

### Accept or refuse an order

The board is the root route, so no navigation is needed. Accept is one tap on the
card's primary button. Refuse is one tap on the secondary button, with no
confirmation dialog and no reason field: `onReject(order.partId)` straight from
the click (`OrderCard.tsx:127`; the buttons come from `cardActions`,
`card-view.ts:68`). The server refuses past the rider boundary
(`canReject`, `card-view.ts:55`), so the one tap cannot do something impossible —
but it can be a mis-tap, and the refusal flag count in settings counts it.

---

## 2. The query behind each screen

| Screen | What it reads | Paged? | Filtered where? |
|---|---|---|---|
| Menu board `/menu` | 1 read of the shop's catalogs, 1 read of queued new items, then **one `vendor_menu_page` call per catalog plus one for the whole shop**, plus 1 library probe | Keyset, capped at 50 per call | Search is a **browser** filter over the rows already loaded |
| Prices sheet | nothing of its own: the rows already on the board | — | — |
| Item photo | `POST` to the photo worker (item route, no model call), then `set_item_photo` | — | — |
| Hours `/hours` | `branch_hours` + `branch_closures` (RLS reads); save = `set_branch_hours` (whole week in one call) | — | — |
| Live orders `/` | `vendor_board(branch_id)`, one Realtime channel on `order_parts` filtered by branch, `vendor_board_card` per change, plus a 60 s re-read while the tab is visible | — | Server-side by branch |
| Accept / refuse | `vendor_order_action(part_id, action)` | — | — |

**Menu board.** `useBoardData.ts:53-80` fires everything in parallel: one
unfiltered page, then one page per catalog, each at `BOARD_SECTION_LIMIT = 50`
(`:15`), plus `pendingNewItems` (`menu-repository.ts:324`, no limit) and the
library probe (`useItemLibrary`, one call). With five columns that is nine
requests before the board paints; with twenty columns, twenty-five. Every write
on the board then calls `reload()`, which repeats the whole fan-out
(`useBoardEditing.ts:117,171`).

`vendor_menu_page` is a proper keyset page: `(sort_order, id)` cursor, limit
clamped to 50, search folded by `menu_search_key` (`0377`, first written in
`0052`, extended by `0152` and `0194`). Two things about it matter:

- **It counts the whole shop on every call.** `counted as (select count(*) from
  filtered)` is read back as `total` on each page (`0377`), so twenty columns
  means twenty-one full counts of the shop's items per board load.
- **The search it offers is never used.** The client always calls it with
  `query: ''` (`useBoardData.ts:55,62`, `showMore` at `:121`); typing in the
  search box filters the rows already in memory (`useMenuBoard.ts:111-117`).
  `menu_search_key` also cannot use an index (`strpos` on an expression), so
  turning the server search on would be a scan per keystroke unless an index is
  added.

**Prices sheet.** No query of its own: it is built from the rows the board
already has, so it can only reprice what has been loaded. Send is a loop of one
insert per item, awaited one after another (`useBulkPrices.ts:87-92`) — there is
no bulk call, and each item is its own pending row for the admin.

**Live orders.** `vendor_board` (latest shape `0217`) returns every open part of
the branch with a card built per part, plus today's sales. The channel is one
subscription per open browser filtered to `branch_id`
(`supabase-orders-repository.ts:130`), one card fetch per change (`:59`), and a
60-second re-read while the tab is visible (`SILENT_FEED_RECHECK_MS`, `:12`,
`:221`). The comment at the top of that file says "there is no timer anywhere in
here"; the safety net is a timer. Worth knowing before the plan calls the board
timer-free.

---

## 3. What breaks first

### One shop with 500 items

1. **Search stops finding things.** Only the first 50 rows of each column are in
   memory, and search filters memory. An item at row 300 of a column is invisible
   to search; the way to it is "Show more" (`GridColumn.tsx:128`), one tap per 50
   rows — six taps before the item exists to be tapped.
2. **The price sheet becomes a wall of inputs.** It renders one text field per
   one-price item loaded, with no search, no sections and no virtualisation
   (`PricesSheet.tsx:41`). 500 items across ten columns is 500 controlled fields
   in one modal on a phone. Sending is worse: 500 sequential inserts
   (`useBulkPrices.ts:87`), no batching, one spinner, and a failure on item 300
   leaves the first 299 sent and the rest not, with a single "some failed" line.
3. **The board load grows with columns, not items.** Nine requests at five
   columns, twenty-five at twenty, each one carrying a full count of the shop's
   items, and the whole set repeats after every save.
4. **The queue in front of the shop grows by one row per item.** 500 repriced
   items is 500 separate admin decisions (below).

### 200 shops

**The vendor dashboard itself does not break at 200 shops.** Every vendor read is
scoped to one vendor or one branch and served by an index that exists:
`items_vendor_idx on items (vendor_id, category_id, is_available)` (`0012`),
`order_parts_branch_status_idx on order_parts (branch_id, status_code)` (`0056`).
Two hundred shops is two hundred separate shops doing their own reads, not one
shared query getting heavier.

**What breaks first is the queue every shop waits in.** The admin approval queue
reads every pending edit from every shop in one response, with no limit and no
paging (`menu-approvals-repository.ts:36-50`), then sorts and filters them in the
browser (`ApprovalsView.tsx:170`), and the admin decides one row at a time.
`item_edits` has an index on `vendor_id` (`0023`) and the one-pending-per-item
unique index (`0052`) — **nothing on `status` or `submitted_at`**, so that read
is a scan of a table that grows with every price change every shop has ever
made, sorted in memory. At 200 shops that read is the first thing to hurt, and
it is exactly the path a shop's price change travels.

The second thing to break is the shop's experience of waiting: a vendor cannot
tell whether a change was approved or rejected (section 5), so at scale the
dashboard's silence turns into support questions.

### Already fine, and should be left alone

- `vendor_menu_page`'s keyset paging (cursor, clamped 50) — the mechanism is
  right; the client's "one page per column" use of it is what needs changing.
- The item library: `library_browse` pages by keyset with a server-side search
  (`library-repository.ts`, `0329`), and the dashboard consumes it properly. This
  is the pattern the menu board does not follow.
- Item photos: 256 px thumbnails, lazy-loaded, a picture never runs the menu
  reader on the item route, and the write order (shrink → upload → confirm →
  write key) is sound.
- Hours: one call saves the whole week (`set_branch_hours`, `0042`).
- The live board: one channel per branch, one card fetch per change, a bounded
  re-read.

---

## 4. Where the vendor dashboard and the admin console do the same work

| Work | Vendor | Admin | Shape |
|---|---|---|---|
| Live order board | `/` — accept, refuse, ready, advance (`vendor_order_action`) | `/admin/board` — assign rider, cancel, confirm | Two boards over the same `order_parts` rows, different actions |
| Refusing a part | one tap, **no reason** | `admin_record_refusal` with a reason code and a note | The same event, two shapes; the reason is only ever captured on the admin side |
| The shop's own details | `/branch` name, address, phones, prep time (`update_vendor_branch`, `0051`); `/branding` logo and cover (`set_vendor_branding`, `0189`) | `admin_edit_vendor` two names, type, delivery mode (`0238`, `0316`); `admin_set_branch_location` | Two editors for overlapping rows, each blind to the other's fields |
| Promos | `/promos` create, toggle active | `/admin/promos` approve, reject | Two views of the same rows, split by power |
| Money | `/payouts` reads (`vendor_payouts`) | `/admin/settlements` writes | Read vs write, not duplication |
| Menu | writes, queues for approval | **no menu editor at all** — `0238`'s own comment says the menu is not reachable from the console | Not a duplicate: the admin only decides |
| Hours | `/hours` only | nothing | A gap, not a duplicate: an admin cannot open or close a shop |

So one build serves both dashboards for **the order lists and the board**, and
for nothing else. The vendor's menu is not a narrower copy of an admin screen,
because the admin has no menu screen to narrow: the shared thing there is the
decision, not the editing. If the plan assumes "the same tables and filters in
both dashboards with the vendor seeing a narrower copy", that holds for orders
and promos, and it does not hold for the menu.

---

## 5. The approval loop

**While a change is waiting**, the shop sees:

- a pill on the card — "Waiting for approval", or "Moving to {category} ·
  waiting for approval" (`BoardCard.tsx:92`, `en-menu.ts:105-106`);
- the drag handle is not drawn, and Move and Remove are disabled in the actions
  sheet with "A change is already waiting for this item"
  (`BoardCard.tsx`, `CardActions.tsx`, `en-menu.ts` `details.alreadyPending`);
- the item sheet's Send is disabled, and the item's row in the price sheet is
  disabled (`PricesSheet.tsx`, `disabled={item.pendingEdit}`);
- a new item that was queued appears in its column, marked as waiting.

There is no way to withdraw a change once sent (`board.ts`, `itemSheet.ts`
header: the database keeps one pending row per item and the vendor cannot remove
it).

**When the admin rejects it, the shop is told nothing.** The pending row stops
being pending, so on the next reload the pill is simply gone and the price is the
old one. There is no notice, no marker, no reason, no history of decisions
anywhere in the vendor area. The only exception in the whole dashboard is item
choices (option groups), which do say "your last change was not approved"
(`OptionsSection.tsx:121`, `opt.rejected`).

**When the admin approves it**, the pill is gone and the new price is there — also
with no message. So approval and rejection look identical until the vendor opens
the card and reads the number, and a shop that repriced twenty dishes has twenty
pills that vanish with no way to tell which decision was which.

This is the single biggest difference between what the dashboard promises ("sent
for approval") and what it delivers (silence), and it gets worse the more shops
there are, because the queue gets longer.

---

## 6. What I could not measure, and what that leaves open

- **No timings.** Nothing here is a latency figure. The counts and the query
  shapes are facts; "slower" is inference from them.
- **Browser search behaviour is read from the code, not observed.** The claim
  that search misses items past row 50 rests on `page()` always being called with
  an empty query and the filter running over `data.items`.
- **Whether the photo path is live in production** depends on
  `NEXT_PUBLIC_MENU_PHOTOS_URL` being configured in that build
  (`src/lib/flags.ts`); the code shows both states.
- **The admin console's own screens** are the other agent's measurement; the
  approval queue is described here only as far as it is the vendor's waiting
  room.
