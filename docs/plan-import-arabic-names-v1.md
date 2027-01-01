# Filling in Arabic names on items that already exist (plan v1)

Status: plan, written 1 January 2027 against `main` at `c3351f5`. Nothing here is
built yet on `main`.

The pharmacy on the test project holds 4,147 items, and 3,918 of them are
English only. An item's name is a two-language object inside `items.name`,
`{"en": "...", "ar": "..."}`: there is no `name_ar` column and no translations
table, and the app picks the side for the phone's language, falling back to
English when the Arabic side is empty
(`packages/catalog/lib/src/data/catalog_mapper.dart:14-24`). So an Arabic phone
shows the pharmacy's English names.

The vendor dashboard can already type an Arabic name on one item
(`web/src/features/menu-board/presentation/components/ItemSheet.tsx:66-75`), and
that edit queues for admin approval. One item at a time is about twenty hours of
browser work for a catalogue this size. This plan adds a second mode to the
existing spreadsheet import that fills the Arabic name on items that already
exist, in bulk, still queued for approval so nothing lands unseen.

The counts, settled: 4,147 items on the shop, 3,918 English only, 229 carrying
an Arabic name already - the 228 oral care products imported on 1 January 2027,
plus one. An earlier draft of this plan quoted 3,919 items, a total read before
the oral care range landed. 229 + 3,918 = 4,147.

## What the import does today, and why it cannot do this

`planSubmission` (`web/src/features/menu-import/domain/proposals.ts:118-133`)
builds each row's proposal, then computes every name-and-category key it answers
to: `texts()` (`:70-72`) returns both the Arabic and the English of a name, and
`itemKeys()` (`:75-79`) returns the cross product of those against the same for
the category. If any one of those keys is already known - from a pending
proposal or a live item - the row is skipped and counted in `alreadyThere`
(`:121`, `:125-128`).

Two consequences for this feature:

* A row carrying the live English name plus a new Arabic name still produces the
  English-only key, which is the key the live item already has. The row
  intersects and lands in `alreadyThere`: the update is skipped.
* A row carrying the Arabic name only produces no key the live item has, so it
  does not intersect, is sent as a new item, and creates a duplicate.

The skip is silent by construction: `alreadyThere` is a bare counter with no
per-row record (`SubmissionPlan`, `:107-111`). That is fine for a create import,
where "already there" is a true and useful answer. It is fatal for an update,
where every row exists on purpose and "skipped" means "the job you asked for did
not happen".

## Update mode is its own pass, never `planSubmission`

Update rows must not go through `planSubmission`, and the existing key set must
not be widened to take them. Either would make the silent skip the default
behaviour for exactly the rows the feature exists to write, and a sheet carrying
both a create row and an update row for the same item would silently drop one of
them.

So update mode gets its own classification pass, in a new module
`web/src/features/menu-import/domain/nameUpdates.ts`, which returns one status
per row and names the line for everything that is not a match:

| status | meaning |
| --- | --- |
| `update` | one live item has this English name; the Arabic name will be queued |
| `replace` | as `update`, but the item already has a different Arabic name and the replace switch is on |
| `hasArabic` | the item already has an Arabic name and the replace switch is off |
| `noMatch` | no live item has this English name |
| `ambiguous` | more than one live item does; nothing is written |
| `alreadyClaimed` | an earlier row in the same sheet already updates this item |
| `pendingEdit` | the item already has a pending proposal, which must not be doubled |
| `missingEnglish` | the row has no English name to match on |
| `missingArabic` | the row has no Arabic name to fill in |

`noMatch`, `ambiguous`, `alreadyClaimed`, `pendingEdit`, `missingEnglish` and
`missingArabic` are refusals: the row is not sent and is shown with its line
number and reason. `hasArabic` is a skip the vendor can turn into `replace`.
`update` and `replace` are what the confirm button sends.

Matching is the shop's own `items` rows, live (`deleted_at is null`), compared on
the English name after the same folding the import already uses for its
double-submit guard (`normalize()` in `proposals.ts:61-68`, exported for this
pass): case, spacing, Arabic letter variants and decoration folded. No fuzzy
matching and no price or category comparison, for the same reason
`docs/plan-pharmacy-photo-attach-v1.md` gives: a wrong Arabic name on the wrong
product is worse than a row listed as unmatched and fixed by hand.

## The proposal is exactly `{"name": {...}}` and nothing else

`buildProposal` (`proposals.ts:81-105`) always emits `is_available` (`:88`),
`photo_ref` (`:89`, possibly null) and `variants` (`:90-94`) besides the name. On
a live item every one of those keys is presence-triggered in
`apply_live_item_edit` (`supabase/migrations/0169_live_item_edit_options_photo.sql:14-136`),
so carrying them on a name update would do three things nobody asked for:

* `variants`: the loop at `:82-110` requires every entry to carry an `id`
  belonging to the item and raises `22023` otherwise. `buildProposal`'s variants
  have no id, so every update row would fail, one refusal at a time.
* `is_available`: `:111-113` sets `items.is_available` from the proposal, and
  `buildProposal` derives it from the sheet's stock column. A name sheet saying
  yes for every row would put every sold-out item back on sale.
* `photo_ref`: `:129-135` tests key presence with `?`, not null, so
  `{"photo_ref": null}` enters the block, passes the type check,
  `menu_photo_key_of_vendor(null, ...)` returns true because `menu_photo_key_ok`
  accepts null, and the function assigns `items.image_key = NULL`. A proposal
  that merely carries a null `photo_ref` clears that item's picture - for this
  shop, all the pictures just attached.

The Arabic side must therefore be sent as exactly `{"name": {"en": ..., "ar":
...}}`: one top-level key, and the live English name inside it. The English is
not optional: `0169:64-66` rebuilds the name with `jsonb_strip_nulls`, so an
absent `en` would be dropped rather than preserved.

The test for this is on the key set, not on the values:
`Object.keys(proposal)` is exactly `['name']`, and a second test approves one of
these proposals and asserts price, availability, category, options and
`image_key` are untouched. A test that only checked both names are present would
pass while the photo was being cleared.

No server change is needed: an edit with `item_id` set routes to
`apply_live_item_edit` in `approve_item_edit`
(`supabase/migrations/0170_approve_item_edit_photo.sql:35-41`).

## Three decisions this plan makes

**1. Overwrite: skip by default, counted separately when asked for.** A row whose
English name matches an item that already has an Arabic name is `hasArabic` and
is not sent unless the screen's replace switch is on. This follows the product's
own pattern for bulk photo attach (`web/src/features/menu-photo-attach/domain/attachRows.ts:103-120`:
`replaceExisting` off by default, the only way to take a picture away from an
item that has one). Silently replacing is the risk worth guarding hardest here,
because the queue is bulk-approved with one click: a catalogue-wide approve would
publish overwrites nobody read. With the switch on, those rows are counted
separately in the preview ("N will replace an existing Arabic name") so the
decision is made once, before anything is sent, rather than discovered later.

**2. Category is not part of the match, and that is deliberate.** Create mode
matches name and category; update mode matches the English name only, because the
job is a name and the sheet may not carry a category column at all. The
consequence is stated rather than hidden: the category column is decorative in
update mode, and a sheet built from another shop's category list still lands on
this shop's items by name. If two items in one shop share an English name, that
row is `ambiguous` and refused, which is the case this rule is safe for.

**3. Nothing at the database level stops a duplicate.** `items` is created in
`supabase/migrations/0004_catalog.sql:15-32` with `name jsonb not null` and no
unique constraint, and no later migration adds a unique index on `items.name`
(the only item-related unique index is `item_edits_one_pending_per_item`,
`0052_vendor_menu.sql:84-85`). So the classification pass is the only guard
against a duplicate create, which is why it is its own pass with per-row statuses
rather than a filter inside the existing one.

## One skip that is load-bearing, not tidiness

`item_edits_one_pending_per_item` (`0052:84-85`) is unique on `(item_id)` where
`status = 'pending'` and `item_id is not null`. The import writes its rows in one
bulk insert (`web/src/features/menu-import/data/menu-import-repository.ts:113-121`),
which is one statement and lands whole or not at all. A second pending edit for
an item already queued would therefore fail the entire insert, not just that row.
The `pendingEdit` status is what keeps a catalogue-wide sheet from failing
wholesale.

## Every shop read is paged

PostgREST answers a bare select with at most the project's `max-rows`, which is
1000 unless the project changed it, and this shop holds 4,147 items. The repo
already says so in its own code: `attach-gateway.ts:79-109` pages the same
`items` table 1000 at a time. I could not read the test project's `max-rows`
setting from here, and with the loop it does not matter.

So all three reads in `menu-import-repository.ts` page: the live items for a
name sheet, the pending edits, and - this one is a fix to code that was already
there - the two reads that build the create import's `existing` key set. That
key set is the only thing stopping a create row duplicating a live item, and a
read that stopped at the cap would miss every item past it and send it again.
The tests cover both: a 1,500-item shop matches a row at position 1,200, and a
create import still sees a live item at position 1,100.

## What the vendor sees

The import screen (`web/src/features/menu-import/presentation/components/ImportView.tsx`)
gets a mode switch above the paste box: "Add new items" (today's behaviour,
default) and "Fill in Arabic names on existing items". In the second mode:

* The sheet needs an English name column and an Arabic name column. The same
  header aliases already accepted (`importRows.ts:18-29`: `name_en`, `english
  name`, `الاسم بالانجليزي`, `name_ar`, `arabic name`, ...) are used, so a vendor
  can export the list from the dashboard and add one column. This mode has its
  own two-column template (`nameTemplateCsv()` in `template.ts`) rather than
  leaving the vendor to guess the header from the hint.
* Check reads the shop's live items and pending proposals through the vendor's
  own session and shows, before anything is sent: how many rows will update an
  item, how many will replace an existing Arabic name (only when the switch is
  on), and how many are refused, broken down by reason, with each refused row
  named by its line number - the same shape as today's ready and problem counts
  (`ImportView.tsx:70-99`). The first ten refusals are drawn and a "show all"
  button draws the rest, so a sheet that refuses thousands can still be read
  line by line rather than summarised into a number nobody can act on.
* Confirm queues one pending row per update, with `item_id` set, in one insert,
  and the done screen says "sent for approval", never "live".

## What does not change

* A normal create import behaves exactly as it does today. `previewImport`,
  `planSubmission`, `buildProposal` and the create branch of the repository keep
  their current behaviour; the new mode is a separate function and a separate
  repository method. The cheapest proof is a test that omits the mode argument
  entirely and asserts the same `toSend` and `alreadyThere` as today, alongside
  the existing create tests staying green.
* The picture rule still applies to create rows: a photo key that is not this
  shop's is still refused at the preview and again in the repository
  (`menu-import-repository.ts:109-112`).
* The bulk approve bar still counts approvals, not calls: update rows are
  ordinary pending edits approved one id at a time by `approve_item_edit`
  (`web/src/features/menu-approvals/domain/bulkApprove.ts:1-18`), so nothing in
  that path is touched.
* No migration. No change to the admin queue, the shop, the vendor row or
  anything on production.

## Files this touches

* new: `web/src/features/menu-import/domain/nameUpdates.ts` - the parser for a
  name sheet, the classification pass, and the proposal builder.
* `web/src/features/menu-import/data/menu-import-repository.ts` - read the live
  items and pending proposals once, and a `submitNameUpdates` method that writes
  one pending edit per update with `item_id` set.
* `web/src/features/menu-import/presentation/useMenuImport.ts` and
  `ImportView.tsx` - the mode switch, the replace switch, the update preview and
  the confirm branch.
* `web/src/features/menu-import/domain/template.ts` - the two-column names
  template.
* `web/src/i18n/en-importnames.ts`, `web/src/i18n/ar-importnames.ts` - the new
  strings, both languages in the same commit, in their own files the way
  `en-photoattach.ts` already does it: `en.ts` and `ar.ts` sit at 327 lines
  against the repo's 350-line cap, and `tools/check_file_size.sh` runs first in
  CI.
* new test: `web/tests/menuImportNameUpdates.test.ts`.

## What this plan does not do

* It does not touch the pharmacy's sheet, the shop, the vendor row or the
  approval queue. The other agent working in that shop is not disturbed.
* It does not run against the test project. The feature is proven by unit tests
  and by a run the shop's owner makes when they choose to.
* It does not fix the fact that the import's create mode matches name and
  category in both languages. Noted, not in scope.
* It carries the item's English name as it was when the sheet was checked,
  because `0169:64-66` rebuilds the name and would drop an absent `en`. If the
  item is renamed in the dashboard between the check and the approval, approving
  the queued edit puts the older English name back. Narrow window, one pending
  edit per item, and the alternative (sending only `ar`) would delete the English
  name outright - so it is a trade, written down here rather than discovered
  later.