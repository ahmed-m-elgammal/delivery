# Plan: a new shop starts from a preset menu, not an empty one

Written 2 January 2027 against `main` at commit `724d2324` (298 files in `supabase/migrations`, highest number 0381). Nothing below is built. This plan and the commit that carries it change no code.

**What Ali asked for, in his words (Signal, 2 Jan 2027, 17:48):** when an admin creates a vendor, say a market, and the vendor opens his dashboard to set up his products, he should not start from zero. He picks a preset that already carries the products common in the Egyptian market, removes what he does not sell, adds a few, and sets his prices. "so it will be easy now somehow for it to setup his market he will delete and add few rather start from the beginning".

**And what he added when he said go (2 Jan 2027, 17:52):** the ticked list is right, and it needs a search across the preset so a vendor can find a category fast instead of scrolling 990 rows. Everything is built and proven on test first. Nothing merges.

**Standing constraint, unchanged:** `marketak-test` only, production untouched, nothing merged until Ali has read it (`AGENTS.md`, opening; `docs/plan-mart-home-kitchen-and-chat-v2.md`, opening).

---

## 0. The shape, in one paragraph

The content already exists and so does the machinery. `library_products` holds **95,249 products on 41 shelves** with our own photos and a price hint (`supabase/migrations/0325_the_item_library.sql`, header); a vendor can already search it in Arabic or English and add one product to his menu at his own price (`0329`, `0330`, `0331`); the dashboard already draws that as a sheet over his menu (`web/src/features/item-library/presentation/components/LibrarySheet.tsx`); and the vendor's spreadsheet import already queues **many** pending rows in one statement (`web/src/features/menu-import/data/menu-import-repository.ts:219-221`). What does not exist is (a) a named preset as data, (b) a screen that shows a whole preset with everything ticked, and (c) an approval that decides a 990-item load **once**. Those three are the build.

---

## 1. Where the preset lives as data

**Two new tables, in the library's own schema family:**

- `library_presets` — `id`, `code` (stable and English, e.g. `market`), `name` jsonb in both languages (the rule `0325` already enforces for a shelf), `note` jsonb, `vendor_types text[]` (which shop kinds are offered it, from `vendor_types.code`: restaurant, market, supermarket, store — `0003_vendors.sql:2-19`), `is_active`, timestamps.
- `library_preset_products` — `preset_id`, `product_id` → `library_products`, `sort_order`, primary key `(preset_id, product_id)`.

A preset is a **list of library products**, not a copy of them. A name, a photo or a shelf corrected in the library fixes every preset that holds it, exactly as `0337` already does for a shop item pointing at a library photo. A preset has no price of its own: the price a shop pays is the vendor's, set on his own item.

**Where the content comes from.** The six sets built on test today are the starting content: market 988, grocery 991, snacks 973, meat 944, herbs 969, produce 97 — 4,962 items, real EGP prices, the catalogue's own photos. Each becomes a CSV in `tools/presets/` (one row per product: library code, sort order) plus one import run that writes the preset row and its membership, in the shape `tools/import_item_library.mjs` and `.github/workflows/item-library-import.yml` already use. The preset is then reviewable as a diff, the way the library's sections are (`tools/item_library/sections_map.py`).

**The problem this grounding turned up, and it is real: four of the six sets can be library lists today and two cannot.** The library keeps six shop types and drops butcher/poultry/fish and fruit and veg (`tools/item_library/RULES.md`, rule 1). So:

| Set | Items | In the library? |
| --- | --- | --- |
| market | 988 | yes — grocery shelves |
| grocery | 991 | yes |
| snacks | 973 | yes |
| herbs | 969 | yes — the roastery shelves |
| meat | 944 | **no** — butcher/poultry/fish was dropped |
| produce | 97 | **no** — fruit and veg was dropped |

Two ways to close it, and this is assumption **A5**:

- **(a) Extend the library to those two types** — two new shelves (`meat_poultry`, `fruit_veg`) in `sections_map.py`, the two types kept in `shops.py`, one re-import. Photos come from the same catalogue zip, so they are still ours. About a day, and it makes the library cover what a market actually sells. Meat is sold by weight, which the schema now supports (`sold_by_weight`/`price_per_kg` in `0004_catalog.sql:29-31`, weighed lines in `0369`-`0378`), so the meat preset's prices are per kilo, not one variant price.
- **(b) Ship meat and produce as their own list** with names and photos outside the library. Cheaper by a day, and it leaves two presets that the library cannot repair and that a corrected photo never fixes.

**Recommendation: (a).** It is the only version where all six presets behave the same way.

**What it does not do:** no admin screen for editing a preset in v1. A preset is a repo file plus an import run, like a shelf today (`0325`, "there is no admin edit screen in v1").

---

## 2. How a vendor gets one: the screen

**Where it sits.** The vendor's menu board, `/menu` (`web/src/app/menu/page.tsx` → `MenuBoardView`), which already draws one column per category with "add item" and "add column" at the end of the columns, and already carries the library button (`LibraryOpenButton`, `LibrarySheet.tsx`). The new entry is a third button beside them: **"Start from a preset"**. It is drawn only when the shop's kind is offered at least one preset, and it is drawn whether the menu is empty or not — a shop that has three items and wants the other 900 is the same case as a new one.

**What the vendor sees before anything lands.**

1. **The presets**, as cards: name in his language, item count, shelf count, and one line saying where the prices come from ("Suggested prices: Cairo shops, 24 Dec 2026"). No numbers are invented: the count is `count(*)` over the preset, and the price line is the library's own `price_hint` fact (`0325`, "piasters, the median of the shops that listed it").
2. **The checklist** for the preset he picks, full screen, nothing written to his menu. Header: "988 items in 41 shelves · 987 selected". Every row is ticked. Rows show the photo, the Arabic name (and the English when the library has one — 2,942 products have none, `0325`), the shelf, and a price field prefilled with the hint.
3. **One button at the bottom**: "Send 987 items for approval". Nothing is live. The queue says "Waiting for approval: Market preset (987)".

**One preset at a time.** A shop with a batch pending cannot start a second one until the first is decided — two batches in flight is two half menus and an approval screen that cannot say what is what.

---

## 3. Ticking and searching a preset against the real approval flow

**Tick at the shelf, not at the row.** 988 rows is not a list a thumb edits. The checklist opens with 41 shelf rows, all ticked, each showing its own count ("Dairy · 84"). A vendor unticks the shelves he does not sell — that is the actual act of "remove what he hasn't" — and opens a shelf only for the exceptions inside it. Row-level ticks exist, and a shelf whose rows are partly ticked says so ("Dairy · 84 · 3 unticked"). This is the part of Ali's idea that got better between his message and this plan, and it is the difference between unticking 25 shelves and unticking 600 products.

**Search across the preset, for both.** The search box sits over the checklist and answers on either the shelf name or the product name, using the fold the repo already owns: `menu_search_key` (0052) through `library_search_key` (`0325`), so جبنة and جبنه are one key and a search in Arabic or English finds the same product. It is the same 3-letters-before-a-request and 300 ms pause the library sheet already uses (`useItemLibrary.ts`, `SEARCH_PAUSE_MS`), and the same escaped prefix (`0329`), because a `%` typed into the box must be a letter. A search result is drawn as a flat list of matching rows with the shelf name on each, so "where is tomato paste" is one word and one tap.

**Paging stays at 24** (`0329` clamps it: "no build can ask for the library in one answer"). The ticked state lives on the screen as a set of codes, so unticking a row on page 1 and scrolling to page 40 keeps it unticked; the header count is the truth, and it is read from the server, not counted from what is on screen.

**Against the approval flow, exactly.** Today every new item a vendor adds is an `item_edits` row, and only an admin can turn it into an item (`0031`, `0032`; `AGENTS.md` rule 6). A preset load does not change that rule. It changes the **unit** of the decision from one row to one batch:

- `preset_submit(p_vendor_id, p_preset_id, p_codes text[], p_prices bigint[])` — security definer, in the shape of `library_add_to_menu` (`0331`): the screen sends codes and prices and **nothing else**. The name, the shelf and the photo key are read from the library row by the server, so no phone can rename a product, move it to another shelf or point it at another picture. It writes one `menu_batches` row and N `item_edits` rows in one transaction, each carrying `batch_id` and the `library_code` that `0331` already stores.
- `approve_item_batch(p_batch_id)` — admin only, **one transaction**: every row of the batch lands or none does. It reuses `approve_item_edit`'s body, lifted into one internal function both doors call, so the validation (name, at least one variant, whole piasters) stays in one place and cannot drift between the single approve and the batch approve. It creates each distinct category **once** and sets `items.sort_order` from the preset's own order rather than `max(sort_order)+1` per row (`0032` does the latter, which is 988 max-scans for one load).
- `reject_item_batch(p_batch_id, p_note)` — closes the batch and its rows with one note.

**Why one decision and not 990.** The admin screen can already approve a selection by looping the single call (`web/src/features/menu-approvals/domain/bulkApprove.ts`, which records that on 1 Jan 2027 a 3,000-row run produced 3,700 refusals and that a run that stops halfway leaves what already landed). For a preset that is 988 round trips, minutes of a browser tab, and a shop left half-loaded if it stops at 400. One batch is one decision an admin can actually read: "Market preset · 987 items · prices: Cairo market, 24 Dec" with the list inside it, and one Approve.

**What a batch refuses:** a caller who is not staff of that store; a preset that is not active; a preset not offered to that shop's kind; a code that is not in the preset; a retired product (`0328`'s own refusal); a price that is not whole piasters or below 1 piaster; more than **1,200 rows** in one batch; and a second batch while one is pending.

**Duplicates are skipped and counted, never refused.** A code already live in the shop's menu or already pending in its queue is left out, and the screen says "12 already on your menu, skipped" before the button is pressed. The check reuses the classification the spreadsheet import already does (`menu-import-repository.ts`, `alreadyThere`) so a preset and a spreadsheet agree on what "already there" means.

---

## 4. What happens to prices

**A preset price is a hint, and an untouched hint cannot reach a customer.** The library's `price_hint` is the median of the shops that listed the product, in piasters, on 24 Dec 2026 (`0325`; `RULES.md`, "a hint only"). It is not this vendor's price and nothing charges it.

- Every row's price field is prefilled with the hint, rounded to the nearest pound for the field, stored as piasters.
- The vendor may change any row, or use the hint for the ones he leaves alone.
- The button is disabled until he ticks one line, once, for the whole load: **"These suggested prices become my prices. I can change any of them later."** That tick is written on the batch row (`price_source = 'hint_confirmed'`) so the admin reads, on the approval card, where 987 prices came from.
- A product with no hint (the library has products whose shops' prices were all outside the sanity band, `RULES.md` rule 5) arrives **unticked** and marked "price needed". A row the vendor ticked with no price is refused by the door, not quietly sent at zero.
- Nothing lands with price 0: the door refuses below 1 piaster.

**After approval**, a price change is what it is today: a queued edit an admin approves (rule 6). The preset gives a vendor a menu in an hour; it does not give him a way around the queue.

---

## 5. The cost

| Piece | Days |
| --- | --- |
| `library_presets` + `library_preset_products` + RLS + `supabase/tests` | 1 |
| `preset_browse` (paged, shelf rows with counts, search, ticked state read server-side) | 0.5 |
| `preset_submit` + `menu_batches` + the duplicate classification + tests | 1 |
| `approve_item_batch` / `reject_item_batch`, `approve_item_edit`'s body lifted into a shared apply + tests | 1 |
| Vendor dashboard: the preset cards, the checklist, shelf ticks, search, prices, Arabic and English, tests | 2 |
| Admin approvals: the batch card, one decision, the list inside it | 0.5 |
| Seed the six presets from the six test sets (matching by library code, unmatched items reported not dropped) | 0.5 |
| Extend the library to meat and fruit and veg, re-import (assumption A5a) | 1 |
| e2e on test, screenshots in `docs/screenshots/`, PR body | 0.5 |
| **Total** | **8** |

**The smallest version that is still useful — 4 days.** One preset (`market`, 988 items, seeded by hand from the set already on test), the checklist with shelf ticks and search, `preset_submit`, `approve_item_batch`, and the one admin card. That is the whole idea, end to end, on one shop kind: a vendor opens his dashboard, ticks off what he does not sell, confirms the prices, and an admin approves 988 items once. The other five presets, the meat and produce library extension, and the per-row price editing inside a shelf are the other four days.

---

## 6. Assumptions I need answered (each changes the build)

- **A1.** The six sets on test are the preset content, and each becomes a list of library codes matched by the library's own fold (name + size). A set item with no library row is **dropped and listed**, never invented. Is a preset allowed to be smaller than today's set if matching loses rows?
- **A2.** Presets are offered by shop kind: market, grocery, snacks and herbs to `market`, `supermarket` and `store`; restaurants and pharmacies see none. Should the admin be able to load any preset into any shop?
- **A3.** Prices: prefilled hint plus one explicit confirmation for the whole load (section 4). The alternative is stricter and much slower — nothing lands until the vendor types each price.
- **A4.** One admin decision per batch (Approve all / Reject all), not one per item. This is the only policy-adjacent change in the plan: the approval itself stays, its granularity moves. Rule 6 in `AGENTS.md` and `docs/decisions-log.md` need the sentence.
- **A5.** Meat (944) and produce (97) are not in the library, because the library's rules dropped butcher and fruit and veg. Extend the library to those two types (recommended, ~1 day), or ship those two presets without library rows?
- **A6.** A shop may hold one pending batch at a time; a preset load never deletes or overwrites an existing item, and unticking only excludes.
- **A7.** A batch is capped at 1,200 rows (the largest preset is 991).

---

## 7. What this does not do

- No production change and no merge: everything runs on `marketak-test`.
- No deletion, no stock count, no per-item price history, no vendor-created presets, no preset editing screen.
- No change to who may approve: `approve_item_batch` is admin-only, like `approve_item_edit`.
- No change to the photo rules: a preset item's picture is a library key, which `0326` and `0337` already allow for any vendor.
- The item library's own known limits stay as they are: 37,760 products have no size in the source, and the shelf mapping is a rule-based first pass (`RULES.md` rule 8).
