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

**The load is an admin bulk insert, not the approval queue.** `AGENTS.md` rule 6 says a vendor's item goes live only after an admin approves it. 3,919 items through that queue one at a time is not a load, it is a month. So this load writes `items` directly as an admin, and says so here rather than quietly working around the rule. What makes that defensible: the rows come from a file Ali supplied, they are written by an admin-run job, and the run prints what it wrote. What it does not do is review 3,919 items for the medicine rule - see section 4.

## 2. Phase 0: the kind, which already exists

`supabase/migrations/0341_a_pharmacy_is_a_kind.sql` already inserts the `vendor_types` row - `pharmacy`, both languages, `sort_order` 3, `on conflict (code) do nothing` - and moves supermarket, store and home_kitchen up one so the pharmacy card sits between restaurants and market. It has been on `main` since 26 December, and the test suite asserts the order it produces (`the pharmacy kind sorts at 3`).

So there is no migration to write for the kind, and this branch does not add one. An earlier draft of this plan carried a `0382` that inserted the same code with `on conflict (code) do update set sort_order = 5`: on a project that already has 0341's row that does not crash, it quietly moves the pharmacy card from position 3 to 5 and overwrites its name. It was dropped, and the test that failed on it is the test that would have caught it in production.

What is left of the kind work is the documents, because a pharmacy card contradicts three of them: `docs/spec-v3.1.md:19` and `:174`, `AGENTS.md` rule 6, and the keyword reasoning in `docs/app-store/listing-en.md:44-46` and `listing-ar.md:43`. `docs/decisions-log.md` gains the row. That is copy, not schema.

## 3. The load itself

One script, `tools/import_pharmacy_catalog.mjs`, run by one workflow, `pharmacy-load.yml`, dispatched by hand with `target` and `confirm` exactly as `item-library-import.yml` does. It reuses that workflow's secrets: `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID` for the bucket, `SUPABASE_PROJECT_REF` / `SUPABASE_DB_PASSWORD` for test. Nothing new has to be provisioned.

Why a separate script rather than an extension of `import_item_library.mjs`: that script's whole job is `library_products` and `library_sections` through the import functions in `0327`, and it is idempotent on a product `code`. A vendor catalogue is different rows in different tables (`vendors`, `categories`, `items`, `item_variants`) with a different key space, and a pharmacy item is not a library product. Bolting a second target onto it would put two unrelated writes behind one guard. The parts worth reusing are reused as they are: the R2 upload call, the resumable manifest, the target/confirm guard, and the read-back check.

Steps in one run:

1. download the catalog zip from the dispatch form and unzip to a work folder;
2. read the 12 JSON files, refuse a row without a name or a price, and print per-file counts;
3. create or find the pharmacy vendor (`vendors.type_code = 'pharmacy'`, slug `pharmacy`), its single branch and its opening hours;
4. create the 12 categories from the file's own `category` field, in the file's order;
5. upload each photo to `menus/<vendor uuid>/<uuid>.webp`, skipping any object already in the bucket, so a stopped run resumes instead of starting over. Paced under Cloudflare's 1,200-per-five-minutes window: 3,918 photos is about 17 minutes of calls;
6. write `items` and one `item_variants` row per item (the price lives on the variant, not the item), in batches of 500, idempotent on `(vendor_id, name->>'en')` so a second run updates instead of duplicating;
7. read the counts back out of the database and fail unless they are the counts the file says.

### The price unit

`item_variants.price` is `bigint` and the schema does not say pounds or piastres. The app settles it: `packages/catalog/lib/src/data/catalog_mapper.dart:163` maps the variant price straight into the app's `pricePiasters` field, so the column is piasters and Ali's 143 EGP is written as 14300. The load prints three prices it finds in the project before it writes anything, so the unit is visible in the run log, and section 6 compares ten items against the file afterwards. A wrong unit is a 100x price on 3,919 products, so it is checked in two places rather than trusted once.

## 4. Medicines: what this load does with them

**Decision of 1 January, Ali's words: "now put everything don't hide or anything".** The whole catalogue loads visible, including the 626 rows in `medicines.json`. He was told the store risk twice - that a delivery app carrying medicines is facilitating their sale under Apple's 1.4.1 and Google's policy, and that the EDA says no app is licensed to sell medicine online - and decided to load them anyway. That is his call to make and this plan records it rather than re-arguing it.

What is still true: the repo rule in `AGENTS.md` rule 6 says no medicine. This load does not change that rule, and the PR that carries the pharmacy kind still has to reconcile it with the spec and both store listings. Loading the rows and changing the written rule are two different acts, and only the first one is happening here.

The mechanism to hide items stays in place at no cost: `--hold-category` and `--hold-file` write a row with `deleted_at` set and `attributes = {"rx_only": true}`, which keeps it out of the menu, the search, the cart and the library while leaving it findable. Nothing uses it on this run. If the pharmacy later supplies a prescription list, holding those items is one re-run with a file, not a code change.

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
5. count what the database holds: items visible, items held (expected zero), photos with a key, and categories - and compare against the numbers the run printed.

## 7. Open items for Ali

1. Which of the 626 medicines are prescription-only, if he ever wants them separated. Nothing is hidden on this load.
2. Whether the English-only names are acceptable for a first look, or the Arabic pass happens before anything is shown.
3. A logo and a cover picture for the shop.
