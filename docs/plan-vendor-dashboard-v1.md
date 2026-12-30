# The vendor dashboard, v1: the shop's week, and what holds at 500 shops

Written 31 December 2026 against `main` at commit `0dae29e`, by reading the code in
`web/`. Nothing here is built and nothing is changed. Every claim about what the
dashboard does today names the file it comes from, so you can check it.

The vendor area is the root route of the Next.js app in `web/` (`web/src/app/`), and
its screens live in `web/src/features/` (`menu-board`, `menu`, `menu-import`,
`menu-photo-import`, `item-library`, `orders`, `hours`, `branch`, `branding`,
`promos`, `payouts`, `vendor-insights`). The admin side is the sibling plan, and
`docs/admin-dashboard-v1.md` describes what the console does today.

---

# The short version

**The dashboard is not thin.** It is 24,052 lines across 17 feature folders, nine
destinations, two ways to add a menu in bulk, a photo upload that goes live at once,
a week of hours saved in one go, and 185 test files under `web/tests`. What hurts is
not a missing screen. It is that almost everything the shop does is one item at a
time, and half of what it does ends in an approval queue the shop cannot see.

**Six things, in the order they hurt:**

1. **The shop cannot mark an item sold out.** The database function exists
   (`set_item_availability`, 0052), the repository wraps it
   (`web/src/features/menu/data/menu-repository.ts:237`), `AGENTS.md` rule 6 says it is
   live by your decision of 16 Dec 2026, and no screen calls it. A restaurant whose
   dish finishes at nine has one lever: pause the whole branch (`/hours/`). That is
   half a day of work and it is the smallest useful step in this plan.
2. **Waiting on the admin is a blind spot.** A queued change shows as a pill on one
   card, there is no list of what this shop has waiting, no notice when it is decided,
   and no reason when it is refused, though the column for one exists
   (`item_edits.review_note`, 0004) and the reject function takes it (`reject_item_edit`,
   0032).
3. **Bulk price work exists, but bulk decisions do not.** The price list
   (`useBulkPrices.ts`, `PricesSheet.tsx`) sends a section's prices together, and the
   database stores one pending row per item, so a section of fifty is fifty decisions
   in the admin (`useMenuApprovals.ts` decides one row at a time).
4. **Photos are one per item, by hand, forever.** 81 items is 81 rounds through the
   camera roll (`useItemPhoto.ts`). The spreadsheet import carries a photo file name
   and nothing more (`importRows.ts:50`), so it cannot attach them.
5. **Hours are already a week in one save** (`useHoursEditor.ts` → `set_branch_hours`),
   but there is no copy-one-day-to-all and no way for the admin to fix a shop's hours.
6. **The two dashboards are two builds of the same console.** Two order cards (288 and
   277 lines, 523 lines of diff), two orders repositories, two order screens. What
   saves this from being a rewrite is that a real shared layer already exists:
   `web/src/components/ui` is 6,349 lines used by both, and the navigation is one data
   file (`nav-model.ts`) with two shells over it.

**The order I would work in:** the sold-out switch, then the shop's view of the
approval queue, then one today screen, then photos in a batch, then bulk menu work,
then hours, then the shared table. Days are engineer-days.

**Three decisions are yours** (Part 6): whether a refusal has to say why, whether a
whole section can be approved as one decision, and whether the two dashboards become
one build.

**Nothing here starts until you say go.**

---

# Part 1: The shop's week, as the code makes them do it

## Day one: the shop does not exist until the admin makes it

| Step | Who | What it takes today | Where |
| --- | --- | --- | --- |
| Create the shop and its login | admin | five fields (type, slug, two names, delivery mode) and one Send; the password is on screen to read out | `VendorCreateForm.tsx`, `create-vendor-login` |
| Put the shop on the map | admin | a pin, in the shop's own manage sheet | `BranchLocationPanel.tsx`, 0235 |
| Shop name, address, prep time, phones | vendor | `/branch/`, one save | `BranchView.tsx` |
| Logo and cover | vendor | two uploads, live at once | `useBranding.ts` |
| Hours | vendor | see below; the week arrives seeded, so this is usually an edit | `useHoursEditor.ts` |
| Sections | vendor | "add column" at the end of the columns: two names and Send | `GridAddSheets.tsx` |
| Items | vendor | one form per item, or a spreadsheet, or a photograph of a printed menu | `GridAddItem`, `useMenuImport.ts`, `usePhotoImport.ts` |
| Photos | vendor | one per item | `useItemPhoto.ts` |

The map pin is the one setup step a shop cannot do for itself. A shop that moves has
to ask the admin. That is hand-holding, and it is one field.

## The taps, counted from the code

| What the shop does | Taps today | Then what |
| --- | --- | --- |
| Add one item | 2 taps plus three fields (name Arabic, name English, price): Menu, "add item" at the foot of a column, Send | one pending row, one admin decision |
| Add a menu of 20 items | 40 taps and 60 fields the long way; about 6 taps the short way (Menu → import → choose file → Check → Confirm) | 20 pending rows, 20 admin decisions |
| Change one price | 4: Menu, the card, the price field, Send | one pending row, one admin decision |
| Change a section's prices | the price list: 1 tap to open, one tap per item, 1 to send. Items with sizes are not in it at all (`useBulkPrices.ts` keeps `variants.length === 1`) | one pending row per item, one admin decision each |
| Add one photo | about 5, plus the camera roll: Menu, card, the photo field, choose, pick. The upload shrinks, uploads, confirms and writes by itself | live at once, no approval |
| Mark an item sold out | **not possible.** The write exists and no screen calls it | the only lever is pausing the whole branch, 2 taps on `/hours/` |
| Set the week's hours | about 16: Hours, then two selects per day (14) and a toggle on each closed day, then Save | live at once |
| Accept an order | 1: Accept on the card | a no-prep part is accepted for them (0119), so it needs no tap |
| Refuse a part | 1: Reject on the card, no reason asked | allowed until a rider is assigned (`canReject`, `card-view.ts`) |

## The weekly loop

Orders are the only thing that happens every day, and that screen is good: the board
is live, the tablet stays awake (`useWakeLock`), the chime repeats on the setting
(`useAlertChime`), and the card carries one primary action (`card-view.ts`). Prices
and photos are the recurring menu work, and both are one item at a time. Hours change
rarely and are fine. So the cost of a hundred shops is not the order board. It is the
menu work, multiplied by a hundred, plus an admin decision for every price in it.

---

# Part 2: What the shop sees while it waits on the admin

Everything a vendor changes on an item except the picture and the sold-out switch is a
pending `item_edits` row an admin approves (`AGENTS.md` rule 6, 0116). What the shop
gets back today:

- **A pill on the card.** "Waiting for approval", or "Moving to {section} · waiting for
  approval" (`MenuBoardView.tsx`, `menuBoard.pending` in `en-menu.ts`). It shows while
  the row is pending, and it is the only sign.
- **A refusal to send a second change.** The database keeps one pending row per item
  (`item_edits_one_pending_per_item`, `itemSheet.ts`), so a second ask is refused with
  23505 and the sheet says "a change is already waiting for this item"
  (`details.alreadyPending`).
- **Nothing when it is decided.** No list of this shop's pending changes, no count, no
  push. `features/vendor-notifications` carries order rows only (0280).
- **Nothing when it is refused.** `reject_item_edit(p_edit_id, p_note)` writes
  `review_note` (0032), the admin screen sends the id alone
  (`menu-approvals-repository.ts`), and no vendor screen reads the column. The one
  exception is an item's choices, where the sheet says the last proposal was refused
  (`optionsEditState`, `OptionsSection.tsx:119`), with no reason either.

So a shop that reprices fifty dishes on Sunday learns on Wednesday that the admin
refused them, by noticing the old prices are still there, and it cannot ask again
until someone works out that the row is gone. That is the guess the brief asks about,
and it is real.

---

# Part 3: Where the vendor dashboard and the admin console are the same screen twice

| Screen pair | Vendor | Admin | Same today? |
| --- | --- | --- | --- |
| Live orders | `features/orders` (3,165 lines), `OrderCard.tsx` 288 | `features/admin-orders` (3,208 lines), `OrderCard.tsx` 277 | two cards, 523 lines of diff, two repositories, one shared hook (`useNow`) |
| Order history | `HistoryView.tsx` on `/history/` | `OrdersListView.tsx` on `/admin/orders/` | two tables over the same orders |
| Money to the shop | `features/payouts` (877) | `features/admin-settlements` (1,806) | different questions, same ledger |
| Numbers | `features/vendor-insights` (578) | `features/admin-analytics` (1,236) | same idea, two builds |
| Promos | `features/promos` (1,105), vendor submits | `features/admin-promos`, admin approves | two lists, one object |
| Shop record | `features/branch` + `branding` | `VendorManage`/`VendorEditForm` + `BranchLocationPanel` | overlapping, split by field |
| Hours | `features/hours` (1,679) | **none** | only the vendor can set hours |

That last row is the one that bites at scale: when a shop's hours are wrong, the admin
has no screen to fix them, so it becomes a phone call. It is the mirror of the map pin,
which only the admin can set.

**What makes one build possible.** The shared layer is already the biggest thing in
`web/src/components/ui`: `Table`, `Sheet`, `StatTile`, `FilterBar`, `TextField`,
`Toggle`, `Pill`, `EmptyState`, `Callout`, `Skeleton`, and `NavShell`, which draws both
shells from one nav model (`nav-model.ts`, nine vendor destinations, twenty admin ones,
four bottom tabs each). Both areas are the same Next.js app, the same i18n provider,
the same tokens, and the same 6,578 lines of dictionaries, checked by
`scripts/check-i18n-keys.mjs` and `check-i18n.mjs` on every run.

So "one build serves both" is not a rewrite. It is: **a list screen is a table plus a
filter plus a sheet, and the difference between the two dashboards is the columns, the
actions and the scope.** Build that once, and the vendor's version of a screen is the
admin's with fewer columns and its own rows. The order card is the first place it pays,
because it is the screen both sides live on.

---

# Part 4: The proposals

Each one names the files it touches, what it costs to build, and what it costs to leave
alone. Every one is Arabic and English in the same commit, with the phone layout built
in: the vendor area goes compact at 899px (`VENDOR_COMPACT_AT`) into four bottom tabs
and a drawer, and every new screen is a sheet on a phone and a table on a desktop, not
a table that shrinks.

## P1. The sold-out switch (the urgent one)

**What.** One tap on a card: out, or back in. On the card's actions sheet
(`CardActions.tsx`) and as a switch in the item sheet (`ItemSheet.tsx`), writing through
`menuRepository.setAvailability` (`menu-repository.ts:237` → `set_item_availability`,
0052), which is live and needs no approval.

**Why first.** The rule in `AGENTS.md` rule 6 already says a shop has this switch. The
code has everything but the button. Today a shop that runs out of a dish either keeps
selling it and refuses the order (which costs it a refusal flag) or pauses the branch
and loses every other order too.

**Cost.** 0.5 to 1 day. One hook call, two places to put it, the two strings, a test
that the toggle writes and the card re-reads. **What it costs to skip:** a refusal every
time a shop runs out, on the shop's record and on the customer's evening.

## P2. What is waiting on the admin, and why it was refused

**What.** A "waiting" strip at the top of the menu board, and a `/menu/waiting/` list:
every pending proposal this shop sent, with what it changes, when, and its state.
Approved, refused, or still waiting. The refused ones say why, using the `review_note`
the admin writes (0032 already stores it; the admin sheet gains one optional field).

**Grounded in.** `pendingNewItems()` already reads the shop's own pending rows
(`menu-repository.ts:317`), `optionsEditState()` already reads one item's last decision,
and the card already renders a pending pill. This turns three partial reads into one
screen.

**Cost.** 1.5 to 2 days. **What it costs to skip:** every refused change is a silent
loss, and the shop's only recovery is to guess and resend.

## P3. One today screen for the shop

**What.** `/` keeps the live board (it is good), and gains a strip above it that
answers four questions in one line each: orders waiting to be accepted, today's sales,
what is waiting on the admin, and what is sold out. On a phone it is the first thing
above the tabs.

**Grounded in.** `vendor_board` already returns `today_sales_piasters`, `is_busy` and
`busy_until` (`order-card.ts`); `MenuBoardView.tsx` already counts sold-out items for
its lead line; `vendor_sales_insights` already answers "today" (`insights.ts`);
`BranchStatusProvider` already knows open, closed and paused.

**Cost.** 2 to 3 days, most of it the layout in two languages on two widths. **What it
costs to skip:** the shop keeps four screens open on a tablet to answer one question.

## P4. Photos in a batch

**What.** Pick up to twenty pictures at once, and match them to items: by name when the
file is named after the dish, by hand otherwise, in one review list with a thumbnail
per row. Every row writes through the door that exists (`set_item_photo`, 0194/0195),
so nothing waits for an admin and nothing new is trusted. The second half: when a
picture already exists in the item library, one tap takes it
(`useItemPhoto.takeFromLibrary`, 0326) and the review list offers the library match it
finds by name.

**Why this shape.** The upload path is already one picture at a time all the way down
(`shrinkItemPhoto` → gateway `upload` → `confirm` → `write`), so the work is a queue in
front of it, not a new storage path. The spreadsheet cannot carry pictures: its photo
column is a file name kept for later matching (`importRows.ts:50`).

**Cost.** 3 to 4 days. **What it costs to skip:** 81 items is 81 rounds, and fifteen
shops have no dish photos yet, which is the gap you already called the real one before
testers.

## P5. Bulk menu work that survives the approval queue

**What, in three parts.**

1. **The price list covers the whole menu and every item.** Today it skips items with
   sizes (`useBulkPrices.ts`) and only sees what the board has loaded (50 per column,
   `BOARD_SECTION_LIMIT`). Both are fixable in the sheet.
2. **A spreadsheet that updates as well as adds.** `planSubmission` skips a row whose
   name and section already exist (`proposals.ts:118`), so re-importing a repriced sheet
   changes nothing. An "update existing" mode turns the same file into detail edits.
3. **Section-level actions:** archive a whole section's items, move a section, set
   availability across a selection. Each is the same `item_edits` row the single-item
   path writes, so the admin queue sees nothing new.

**The other half, in the admin.** A decision per row is the bottleneck, not the vendor's
taps: fifty repriced dishes are fifty approvals (`useMenuApprovals.ts`). Approving a
whole submission in one action can be built today as one call per row
(`approve_item_edit` takes one id), and as one transaction only with a migration.

**Cost.** 4 to 6 days on the vendor side, 2 to 3 on the admin side. **What it costs to
skip:** the price list stays a half-tool, and every repricing costs the admin a decision
per dish.

## P6. Hours: the week in one go, both ways

**What.** What is missing is small and specific: a "copy this day to the rest" on
`HoursWeekCard.tsx`, a second window per day (the screen already warns when the table
holds one, and a save would collapse it), and an admin screen that edits a shop's hours
so a wrong week is not a phone call.

**The reason this is not cosmetic.** A shop is created with seven days of 00:00 to
00:00 (`0240_default_branch_hours.sql`), which `vendor_is_open` reads as open all day,
so a shop that never narrows its week is orderable at three in the morning and a
refusal at three in the morning is the shop's fault, not the platform's. The week is
safe by default against being invisible, and wrong by default against the clock.

**Cost.** 1 to 2 days. **What it costs to skip:** the admin keeps fixing hours by
asking the shop to do it.

## P7. The shared table, and the order card first

**What.** One list component (table, filters, saved filter state, a sheet for the row)
that both dashboards use, and the order card rebuilt once on it with two column sets.
The vendor's card shows what the kitchen needs; the admin's shows what dispatch needs;
both read the same shape from the same repository.

**Why it is last and why it is worth it.** It is the only item on this list that changes
code other people are working in, and it is the one that stops the two dashboards
drifting further apart. 24,786 admin lines and 24,052 vendor lines with two order cards
is where the next year of work doubles.

**Cost.** 4 to 5 days for the first screen pair (orders), then roughly a day a screen.
**What it costs to skip:** every new screen is written twice, in two languages, with two
sets of tests.

---

# Part 5: The order of work

| # | Step | Days | Why here | What it costs |
| --- | --- | --- | --- | --- |
| 1 | P1 sold-out switch | 0.5–1 | the rule already promises it, and the write exists | nothing to run; one screen and two strings |
| 2 | P2 waiting list and refusal reason | 1.5–2 | makes every later queue change visible | one optional note field in the admin sheet |
| 3 | P3 today strip | 2–3 | the shop stops hunting across four screens | one screen, reads that already exist |
| 4 | P4 photos in a batch | 3–4 | the real gap before testers | a queue in front of the existing upload |
| 5 | P5 bulk menu work | 4–6 (+2–3 admin) | the recurring weekly cost, at any shop count | the largest single piece |
| 6 | P6 hours both ways | 1–2 | small, and it ends a phone call | one screen pair |
| 7 | P7 shared table and order card | 4–5, then ~1 a screen | stops the double build | touches shared code, so it wants a quiet week |

**Smallest useful first step:** P1, one day, no migration, no shared code, and it closes
a hole the rules already say is closed. It also proves the pattern for everything after
it: one write that exists, one place to put it, both languages, both widths.

---

# Part 6: Three decisions that are yours

1. **Does a refusal have to say why?** The column exists (`review_note`) and the reject
   function takes it. If the answer is yes, the admin's reject sheet gets one optional
   field and the shop reads it on the waiting screen. If no, the shop is told only that
   it was refused.
2. **Can a whole submission be approved as one decision?** Fifty repriced dishes are
   fifty decisions today. Approving a batch is either a loop of one call per row (no
   migration, no new rule) or one new function (one transaction, one audit line).
3. **Do the two dashboards become one build?** P7 says yes, one screen at a time,
   starting with orders. The other reading is that they stay two builds and share only
   `components/ui`. That is a year of two-fold work, and it is worth choosing on purpose
   rather than by drift.

One more, smaller: **photos in a batch, matched how?** By file name, by hand in a review
list, or from the library first. My pick is all three in that order, because a shop that
has already used the library should not photograph anything twice.

---

# Part 7: Method and what this does not cover

Read from `web/src` at `0dae29e`: every tap count above comes from the handler that
receives it, not from a screenshot. Line counts are `wc -l` on the folders named. The
admin side is measured here only where it duplicates the vendor side; the console's own
plan is its own document.

Not covered: the customer app, the rider side, and anything in the release lanes. No
migration is proposed except where named in P5 and P6, and none of it starts before your
go.
