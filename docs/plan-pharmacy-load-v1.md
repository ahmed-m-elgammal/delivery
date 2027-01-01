# Plan: load the pharmacy catalogue onto test

Written 1 January 2027 against `main` at the commit this branch was cut from. Nothing in this plan has run. It exists so the load can be read before it happens, and so the run that does it is one command with its numbers printed.

The source is Ali's file: 3,919 rows over 12 JSON files, four fields per row (`category`, `name`, `price`, `image`), and 3,918 webp photos. English names only. Counts per file were read from the file itself, not from the brief:

| file | rows |
| --- | --- |
| personal-care | 1,322 |
| skincare | 706 |
| medicines | 626 |
| mother-baby | 395 |
| vitamins-supplements | 301 |
| women-care | 140 |
| first-aid | 134 |
| equipment-homecare | 104 |
| beauty-cosmetics | 96 |
| fitness-diet | 51 |
| sensual-wellness | 41 |
| optics | 3 |
| **total** | **3,919** |

One item has no photo of its own, which is why there are 3,918 images.

## 1. The two decisions this plan rests on

**Photos go in the pharmacy's own folder, not the shared library.** The bucket's public read route serves exactly four key shapes (`workers/menu-photos/src/config.ts`): `menus/<vendor uuid>/<uuid>.<ext>`, `brands/<vendor uuid>/<uuid>.<ext>`, the derived thumb, and `library/<product uuid>/<uuid>.webp`. The shared product library is the `library/` shape, and that is the shelf every vendor browses. The pharmacy's photos therefore go under `menus/<pharmacy vendor uuid>/<uuid>.webp` - its own folder, keyed by its own vendor id, invisible to the library and to every other shop. No worker change is needed and no new key pattern is introduced.

**The rows go in through the dashboards, and the queue still decides.** `AGENTS.md` rule 6 says a vendor's item goes live only after an admin approves it, and that rule stays. The items arrive through the vendor dashboard's menu import, they land in `item_edits` as pending, and an admin approves them - in bulk, because the queue approves one click at a time today and 3,919 clicks is not a load. Nothing in this plan writes `items` directly.

The one part that cannot go through a dashboard is the photos, at this size: the item photo picker takes one picture at a time and the allowance is 60 a day. Those go to the bucket directly, under the pharmacy's own folder, and section 3 says exactly what that does and does not do.

## 2. Phase 0: the kind, which already exists

`supabase/migrations/0341_a_pharmacy_is_a_kind.sql` already inserts the `vendor_types` row - `pharmacy`, both languages, `sort_order` 3, `on conflict (code) do nothing` - and moves supermarket, store and home_kitchen up one so the pharmacy card sits between restaurants and market. It has been on `main` since 26 December, and the test suite asserts the order it produces (`the pharmacy kind sorts at 3`).

So there is no migration to write for the kind, and this branch does not add one. An earlier draft of this plan carried a `0382` that inserted the same code with `on conflict (code) do update set sort_order = 5`: on a project that already has 0341's row that does not crash, it quietly moves the pharmacy card from position 3 to 5 and overwrites its name. It was dropped, and the test that failed on it is the test that would have caught it in production.

What is left of the kind work is the documents, because a pharmacy card contradicts three of them: `docs/spec-v3.1.md:19` and `:174`, `AGENTS.md` rule 6, and the keyword reasoning in `docs/app-store/listing-en.md:44-46` and `listing-ar.md:43`. `docs/decisions-log.md` gains the row. That is copy, not schema.

## 3. The load itself, through the dashboards

**Ali's constraint, 1 January: "just about loadign data not through sql but through dashboards okay ?"** So the rows go in the way a vendor's rows go in, and nothing writes the tables directly.

### The items

The vendor dashboard's menu import (`web/src/features/menu-import`) already takes a file. Its columns, read from `domain/importRows.ts`, are `name` or `name_ar`/`name_en`, `category`, `size`, `price`, `in_stock`, with header aliases in both languages. There is no picture column in what it expects, and a picture cell - if a sheet carries one - may only be a photo key the shop already stores (`menus/<shop uuid>/<photo uuid>.<jpg|png|webp>`, `domain/photoRef.ts`), and a sheet that names a file is refused row by row before anything is queued - a file name would be queued as a `photo_ref` that `approve_item_edit` refuses (0373). It turns the file into a preview, and on confirm it writes every row as one bulk insert into `item_edits` with `status = 'pending'` - one statement, so it lands whole or not at all. 3,919 rows in one statement is untested here and may hit a request-size limit; if it does, it fails loudly rather than halfway, and the answer is to submit the file in a few parts.

The converter this plan needs is therefore small and it is a CSV, not a script that writes: Ali's 12 JSON files become one CSV in that shape, with `name_en` filled and `name_ar` left empty, `category` from the file's own `category`, `price` in whole pounds as his file has it, and `in_stock` true. It writes no picture column: the pictures go on the items after they are approved.

### The approvals, which is the part that had to be built

Every imported row waits in the admin queue, and the queue approved one item per click. At 3,919 that is 3,919 clicks, so this branch adds a bulk approve to the admin console (`web/src/features/menu-approvals`): a tick per row, select-all for one store, and a bar that approves the selection.

What it does not do is decide anything. It calls the same `approve_item_edit` / `approve_category_edit` the single button calls, one id at a time, in a loop. A selection is always one store's queue - a tick on another store's row is refused rather than merged. A row whose choices cannot be read is skipped, because the single button is disabled for it, and the bar says how many were left alone.

**The queue also carries a chip per store now, and that is how you reach the pharmacy.** The queue is one list for every shop, oldest first, and it draws a hundred rows at a time - so a new pharmacy's 3,919 rows would sit at the bottom and never be drawn. Picking the pharmacy's chip narrows the list to that shop, and select-all then means that shop's rows on screen. Nothing else about the queue changes: the counts at the top are still every shop's.

**A refusal halfway does not undo what landed.** There is no transaction across separate calls and inventing one would mean a second approval path, which is the thing this must not add. So the run keeps going, reports "N approved, M not approved", and leaves the M rows ticked in the queue so they can be looked at one at a time. `web/tests/menuApprovalsBulk.test.ts` pins that behaviour, including the failure in the middle.

### The photos, which the dashboards cannot do at this size

The import does not upload anything. A picture cell that carries a stored key does attach that picture, at approval and in the same call (0373 validates the key against the item's own vendor with `menu_photo_key_of_vendor` and writes it into `items.image_key`); the upload itself, and any picture on a sheet with no key, goes in one at a time through the item photo picker, where the per-account allowance is 60 a day. 3,918 photos is about 65 days of picking by hand.

So the photos are the one part that cannot go through a dashboard. The route that remains is the bucket directly, with the credentials the repo's own workflows already hold, under `menus/<pharmacy vendor uuid>/` - the pharmacy's own folder, not the shared library.

`tools/import_pharmacy_photos.mjs` and `.github/workflows/pharmacy-load.yml` on this branch are that route, and they upload. The script writes no database row and creates no item, and it refuses a photo whose path resolves outside the catalog it was given.

The workflow refuses unless `test` is typed in the confirm box, and it applies no migrations - `db-apply-branch-to-test.yml` exists because applying a branch's schema to the shared test project bit the project on 6 December, and a photo upload has no business changing a schema.

**It does read the test project once, before it uploads anything.** One query proves the vendor id is a pharmacy on the test project, and it refuses to run at all if it cannot prove it is holding test rather than production. That read is the only database access the job has; it writes nothing. It is here because a valid but wrong id would otherwise put 3,918 photos in another shop's folder.

**What this leaves open, plainly, depends on which sheet goes in.**

A sheet whose picture column carries stored keys attaches its pictures itself: each approval validates the key against the item's own shop and writes it into `items.image_key`, so there is no second step. That is the load running tonight, whose sheet was built with real keys.

A sheet with no picture column - which is what `tools/pharmacy_catalog_to_csv.mjs` now writes, because a spreadsheet cannot carry a key - leaves the bucket's 3,918 photos pointing at nothing. Attaching those is a small piece of work of its own: the bulk photo attach screen at `/menu/photos` (PR 913), which takes a name, category and key per row and runs after the items are approved. Either way it has to be settled before the shop is shown to anyone, because a pharmacy with 3,919 blank tiles is not a shop.

### The order of work

1. one CSV built from the 12 files;
2. the pharmacy vendor created on test from the admin console (`vendor_types` already carries the kind, from 0341) - first, because its id is the folder the photos go in;
3. photos uploaded to `menus/<vendor uuid>/` by the workflow, with that id;
4. the CSV imported in the vendor dashboard, in one submission or a few if the size refuses;
5. the queue approved in bulk, one store at a time, in the admin console;
6. the photos attached to their items, if that piece is built by then;
7. the shop opened and checked against the file.

### The price unit

`item_variants.price` is `bigint` and the schema does not say pounds or piastres. The app settles it: `packages/catalog/lib/src/data/catalog_mapper.dart:163` maps the variant price straight into the app's `pricePiasters` field, and the menu import's own row type is called `pricePiasters`, so the column is piasters and Ali's 143 EGP is stored as 14300.

The CSV carries whole pounds, because that is what his file has, and the import multiplies. That multiplication is the one place a 100x error could enter, so section 6 checks it where it can be seen: ten items read off the shop page against the same ten in his file. A price check in the upload script would prove nothing now - the script only moves photos.

## 4. Medicines: what this load does with them

**Decision of 1 January, Ali's words: "now put everything don't hide or anything".** The whole catalogue loads visible, including the 626 rows in `medicines.json`. He was told the store risk twice - that a delivery app carrying medicines is facilitating their sale under Apple's 1.4.1 and Google's policy, and that the EDA says no app is licensed to sell medicine online - and decided to load them anyway. That is his call to make and this plan records it rather than re-arguing it.

What is still true: the repo rule in `AGENTS.md` rule 6 says no medicine. This load does not change that rule, and the PR that carries the pharmacy kind still has to reconcile it with the spec and both store listings. Loading the rows and changing the written rule are two different acts, and only the first one is happening here.

Hiding an item later is not a code change either, but it is not this load's job: `items.deleted_at` keeps a row out of the menu, the search, the cart and the library while leaving it findable, and `items.is_available` is the sold-out switch. Both are ordinary admin and vendor actions, and neither needs a script. The photo upload writes no rows at all, so it cannot hide or unhide anything.

The split inside the 626 - which are prescription-only - is still an open item, and it is a clinical call that needs a list from Ali or from the pharmacy's pharmacist, not a keyword filter. It no longer blocks the load.

## 5. What is not in this load

- **Arabic names.** The file is English only. Both `vendors.name` and `items.name` are jsonb in both languages, and the app is bilingual, so 3,919 items will show an English name in an Arabic UI. The load writes `{"en": ...}` and no `ar` key. Translating 3,919 product names is its own job and it is not machine-translated silently.
- **Stock counts.** Not built for any kind, and the plan for pharmacies argues against it: `items.is_available` is the sold-out switch and it is enough.
- **Brand, pack size, form.** `items.attributes` can hold them; nothing writes them and nothing reads them.
- **A logo and a cover.** The vendor needs both before it looks like a shop. `brands/<vendor uuid>/` is the key shape; someone has to choose the pictures.

## 6. Verification, on test, not from logs

After the run, with the admin console and the app pointed at test:

1. the pharmacy card appears on home, with its name and its notice line;
2. the shop page lists 12 categories in the file's order;
3. open ten items chosen at random and compare name, price and photo against the source file - the photo has to be the item's own, not a placeholder;
4. search for a medicine by name and confirm it comes back, since this load holds nothing back;
5. count what the database holds: items, categories, and how many items carry a photo key - the last one is zero until the photos are attached, which section 3 says is not built yet, so it is a check of what was expected rather than a failure.

## 7. Open items for Ali

1. Which of the 626 medicines are prescription-only, if he ever wants them separated. Nothing is hidden on this load.
2. Whether the English-only names are acceptable for a first look, or the Arabic pass happens before anything is shown.
3. A logo and a cover picture for the shop.
