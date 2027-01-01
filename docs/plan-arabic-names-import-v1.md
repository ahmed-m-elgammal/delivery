# Plan: filling Arabic names on live items from a sheet (v1)

Status: proposed. Not built. Test project only.

## The problem

3,918 live items carry only an English name, and 229 carry Arabic (the 228 oral
care items imported on 2 January plus the one item used to prove the mechanism). The shop's `items.name` is one
two-language object (`{"ar": "...", "en": "..."}`), and the app shows the
Arabic side, falling back to the English name when it is empty
(`packages/catalog/lib/src/data/catalog_mapper.dart`, `CatalogMapper.text`).
So today the shop reads in English in an Arabic app, and the only door that
fills the `ar` key on an item that already exists is the item sheet, one item
at a time.

## How the import matches a row today

- Each sheet row becomes a proposal (`web/src/features/menu-import/domain/proposals.ts`,
  `buildProposal`).
- `planSubmission` drops a row whose name and category match a pending edit or a
  live item, comparing both language sides after normalising case, spacing and
  Arabic letter variants (`itemKeys`, `normalize`).
- What survives is inserted into `item_edits` with `item_id = null`
  (`web/src/features/menu-import/data/menu-import-repository.ts`, `submit`).

The guard's whole job today is "never queue a second copy of an item". It has no
notion of a row that is about an item that already exists, which is why a sheet
carrying the English name plus a new Arabic name is counted as already there and
skipped.

## What an update mode would do

1. **Screen.** A second mode on `/menu/import`, "fill Arabic names on existing
   items", offered only when the sheet has a `name_ar` column. Same upload, same
   preview, a different plan.
2. **Match.** On the English name alone, exact after trimming and collapsing
   runs of spaces. The repository already reads the vendor's live items with
   their names for the guard, so no new query is needed.
3. **Row outcomes.** Exactly one live item with that English name: an edit for
   that item. No match: "no item with this English name", and nothing is
   created. Two or more: "more than one item has this name", and nothing is
   queued. No Arabic in the row: "nothing to fill". The item already carries
   that same Arabic name: "already there", so a re-run is idempotent.
4. **The proposal is exactly `{"name": {ar, en}}` and carries nothing else.**
   `en` is the live item's English name, read at submit time. This is not
   optional: `apply_live_item_edit` (0169:64-66) rebuilds the name with
   `jsonb_strip_nulls`, so an absent `en` is dropped rather than preserved.

   Carrying nothing but the name is just as load-bearing, because every write in
   `apply_live_item_edit` is presence-triggered (`if v_p ? 'key' then ...`). The
   import's normal proposal (`buildProposal`, proposals.ts:81-100) always emits
   `is_available`, `photo_ref` and `variants` as well, and on a live item each of
   those does damage:
   - `variants` (0169:82-111) requires every entry to carry an `id` that belongs
     to the item and raises 22023 otherwise. `buildProposal`'s variants carry no
     id, so every update row would be refused one at a time.
   - `is_available` (0169:112-114) sets the live item's availability from the
     sheet's `in_stock`, so a name sheet saying yes everywhere would put every
     sold-out item back on sale.
   - `photo_ref` is the worst: 0169:130-136 tests key presence with `?`, not
     null, so `{"photo_ref": null}` enters the block, passes the type check, and
     assigns `items.image_key = NULL`. A name-only sheet would strip every
     picture in the shop.

   Tests must therefore assert `Object.keys(proposal)` is exactly `['name']`, and
   that approving one of these edits leaves price, availability, category,
   options and `image_key` untouched. A test that only checks both names are
   present would pass while the photo is being cleared.
5. **Queue.** One `item_edits` row per item, with `item_id` set. Same table, same
   status, same screen. `approve_item_edit` (migration 0373) sees a non-null
   `item_id` and applies the edit to the live item instead of creating one, so
   the admin queue and its bulk approve are unchanged.
6. **The guard change, precisely, and scoped to update rows only.** In update
   mode `planSubmission` does not use the live name+category key set to skip. It
   uses two other checks: the live item already has an Arabic name at all (skip,
   whatever that name is), and the item already has a pending edit (skip).
   Create mode keeps its existing double-submit guard untouched: a create row
   can never satisfy either update check, and if the new rule were global the
   create path would lose its duplicate protection, which is a worse bug than
   the one being fixed.

   Skipping an item that already has Arabic matches how the photo attach (913)
   treats an item that already has a picture. If a sheet should be allowed to
   replace an existing Arabic name, that has to be a separate counted outcome in
   the preview ("N will replace an existing Arabic name") so the number is
   visible before anyone approves, never a silent overwrite.

   The pending-edit skip is load-bearing, not tidiness: the unique index
   `item_edits_one_pending_per_item` on `(item_id)` where `status = 'pending'`
   and `item_id is not null` (0052:84-85) makes a second pending edit for the
   same item fail the whole bulk insert, not just that row. Without the skip, a
   catalogue-wide sheet would fail wholesale.

## Duplicate risk, and how each is closed

- **Two live items share an English name** (this shop has them: the same product
  can sit in two sections) → refused as ambiguous, never guessed.
- **Losing the English name** → impossible when `en` comes from the live row; a
  test should assert that an `ar`-only sheet still writes both names.
- **Queueing the same item twice** → the pending-by-item check, which also
  keeps a second row from failing the whole bulk insert against the unique index
  `item_edits_one_pending_per_item`.
- **Replacing Arabic names that are already right** → an item that has any
  Arabic is skipped in update mode, so the 229 existing names cannot be
  overwritten by a catalogue-wide sheet.
- **Creating an item by accident** → update mode never inserts an item; it only
  writes `item_edits` rows with `item_id` set.
- **Matching the wrong item** → exact on the whole English name, no fuzzy
  matching; a near miss is listed for a human, not applied.

## Scope and effort

`web/src/features/menu-import` only: proposals, repository, screen, tests. No
migration, no new RPC, no server change, nothing in the app: an edit with an
`item_id` already routes to `apply_live_item_edit` (0170:35-41). About half a day
with tests. The sheet is one row per item: English name, Arabic name, 3,918 rows.

Out of scope: Arabic names for the 22 sections (they have their own rename door
with approval), and anything about how the app displays names, which already
works.
