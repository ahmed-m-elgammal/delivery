# Plan: pharmacies as a vendor kind, selling health products

Written 26 December 2026 against `main` at commit `9a9e347` (264 files in `supabase/migrations`, highest number 0340; 188 files in `supabase/tests`). Nothing below is built. This is a plan and the commit that carries it changes no code.

Every "Marketak has" and "Marketak lacks" claim was read in the repo at that commit, and each one names the file. Where I could not check something, section 5 says so.

**The decision this plan rests on.** You decided tonight that pharmacies sell shelf goods only: "use just selling anything that is not need prescription". That is a smaller build than a pharmacy and it is also the only shape that stays on the right side of the Egyptian regulator, so it is the shape below.

**Standing constraint, unchanged:** everything is proven on `marketak-test`, production is migrated once by hand at the end, and nothing merges without your word (`docs/plan-mart-home-kitchen-and-chat-v2.md`, opening; `.github/workflows/production-migrate.yml:20-24`).

---

## 0. The one thing to say yes to before any code

A pharmacy card is a visible claim about the app, and the repo currently makes the opposite claim in three places. `docs/decisions-log.md` says a decision is never changed without a new message from you. Tonight's message is that message, so this is a reversal rather than a violation, but the three documents have to move in the same commit as the kind:

| Where | Line | What it says now | What it has to say |
| --- | --- | --- | --- |
| `docs/spec-v3.1.md` | 19 | "No medicine, meaning nothing that needs a doctor's recommendation or a prescription. There is no pharmacy vendor type (Ali, 3 Dec 2026)." | Pharmacies are a vendor type selling health products; no medicine, and the definition of medicine is in section 3 |
| `docs/spec-v3.1.md` | 174 | Non-goals: "No medicine or prescription items." | Stays true, and gains the shelf-goods sentence |
| `AGENTS.md` | 62 | Rule 6: "No medicine or prescription items." | "No medicine. A pharmacy sells health products only, and an item that is a medicine is never listed, whatever the vendor uploads." |
| `docs/app-store/listing-en.md` | 44-46 | "`pharmacy`, `medicine` ... the app has no pharmacy and sells no medicine" | The keyword reasoning changes: the app now has a pharmacy and still sells no medicine, so the keyword decision is a byte-budget question, not a truth question |
| `docs/app-store/listing-ar.md` | 43 | "`صيدلية`, `دواء` ... the app has no pharmacy and sells no medicine" | Same |
| `docs/decisions-log.md` | new row | | The decision of 26 Dec, with your words, pointing at this plan |

The listing matters as much as the spec. Today both files tell a reviewer the app has no pharmacy, and both use that as the reason a keyword was left out. If the app ships with a pharmacy card while the listing copy says otherwise, the reviewer finds the contradiction before the customer does.

Nothing else in the repo contradicts a pharmacy. There is no code that refuses the kind, and no test that asserts the absence of one.

---

## 1. The kind itself

### 1.1 What already exists

**In the database.** `vendor_types` (`supabase/migrations/0003_vendors.sql:2-13`) is `code`, `name` jsonb in both languages, `icon_key`, `sort_order`, `is_active`, `item_attributes_schema`. Four rows are seeded (`:15-19`): restaurant, market, supermarket, store. A vendor carries `type_code` (`:23`). Adding a kind is an insert (`docs/schema-v1.md`, design decision 1), and nothing in the schema refuses a fifth code.

**In the app.** `packages/catalog/lib/src/domain/vendor_kind.dart` states the contract in its own comment: "a new kind needs its `vendor_types` row and its badge and nothing else." The machinery behind that:

- `CatalogMapper.vendorKinds` (`packages/catalog/lib/src/data/catalog_mapper.dart:85-112`) builds one card per active type row, in the table's sort order, and drops any kind with no open vendor, so the card appears the day a pharmacy opens and leaves when the last one closes.
- `_kindGroups` (`:114-123`) folds `supermarket` and `store` into one `market` card and maps `home_kitchen` to `home_food_made`. Pharmacy needs no entry: it is its own card.
- The label falls back to the row's own bilingual name for any code the app has no copy for (`packages/catalog/lib/src/presentation/home_kind_labels.dart:17-28`).
- **The badge already ships:** `packages/shared_ui/assets/kinds/pharmacy.png`, beside restaurant, market and home_food_made.
- **Both labels already ship:** `kindPharmacy` is "Pharmacy" (`packages/catalog/lib/l10n/catalog_en.arb:162`) and "صيدلية" (`catalog_ar.arb:74`).
- The row draws two-up or one-up by width (`packages/catalog/lib/src/presentation/widgets/vendor_kind_cards.dart:36-40`), so a fifth card changes no layout maths.
- The admin console's vendor-type picker reads `vendor_types` live (`web/src/features/admin-vendors/data/supabase-vendors-repository.ts:182-187`), with a constant only as a demo fallback (`VendorCreateForm.tsx:49-53`), so pharmacies become creatable the moment the row exists.

The same is true of `home_food_made`: art and copy in the app, no row in the database. That kind is one insert away whenever you want it.

### 1.2 What is automatic once the row exists

| Surface | Why it needs nothing |
| --- | --- |
| Home kind row and the filter behind it | Built from `vendor_types` plus the vendors themselves (`catalog_mapper.dart:85-112`) |
| Vendor list, vendor page, menu, cart, checkout, order tracking | Kind-agnostic; nothing branches on `type_code` except one badge |
| Search | `search_dishes` (`supabase/migrations/0078`) searches items, not kinds |
| Admin console: create, edit, list | The type picker reads the table live (`supabase-vendors-repository.ts:182-187`) |
| Admin orders, settlements, rider board | They read the order, not the kind |
| Fees, commission, ledger, push | None of them knows what kind a vendor is |

### 1.3 What still has to be created, exactly

1. **One migration** inserting the row: `code 'pharmacy'`, `name {"ar":"صيدلية","en":"Pharmacy"}`, a `sort_order` after market, `is_active true`. No other column.
2. **One subtitle in both ARBs**, if you want the card to carry a line the way market does ("Groceries"). `home_kind_labels.dart:30-38` returns null for any kind without one, so this is optional and the card reads its name alone without it.
3. **One line in `packages/catalog/lib/src/presentation/widgets/vendor_card.dart:25-28`.** The placeholder glyph for a vendor with no logo switches on `restaurant` and otherwise draws a shopfront. A pharmacy with no logo draws a shopfront until a case is added. This is the only place a kind is hardcoded in the app that a customer would notice.
4. **The notice line on the shop page** (section 2.4).
5. **The documents in section 0.**

That is the whole of the kind. Half a day, most of it the documents and the golden for the new card.

---

## 2. What a pharmacy needs beyond a food shop

Short answer: less than you would think, now that medicine is out.

### 2.1 Availability is already there

`items.is_available` is the sold-out switch (`supabase/migrations/0004_catalog.sql:22`), it goes live instantly with no approval (`set_item_availability`, `0052_vendor_menu.sql`, named in `AGENTS.md` rule 6 as one of the two live vendor writes), and the menu, the cart and `place_order` all respect it. A pharmacy that runs out of a shampoo marks it sold out and the app stops selling it. Nothing to build.

### 2.2 The Mart's stock ledger is overkill for this, and I would not build it

The Mart plan designs `items.stock_qty` plus an append-only `item_stock_movements` table, a purchase record, a row lock inside `place_order`, and three restore paths (`docs/plan-mart-home-kitchen-and-chat-v2.md`, phase 4). It is the right design for your own shop, where you need to know what you paid and what is left.

For a pharmacy shelf it is the wrong size:

- The pharmacy already knows its own shelf. It is not Ali's inventory, and the count would be typed by a pharmacist who has a real stock system behind the counter.
- Every restore path is a place to be wrong, and a wrong count in a pharmacy is a customer told "available" for something that is not there, which is the failure the count was supposed to prevent.
- The sold-out switch already answers the only question the customer has: can I buy this now.

**Recommendation:** phase 1 ships with the switch and no count. If the pharmacy later wants "only 2 left", that is the Mart phase 4 work applied to a second kind, and it should be built once, for both, rather than as a pharmacy-shaped version now.

### 2.3 Hours

`branch_hours` and `branch_closures` exist, `vendor_is_open` is the single definition of open (`0034_catalog_vendor_cards.sql`), the vendor page returns the whole week through `vendor_page_hours` (`0163_vendor_page_hours.sql`), and the hours block draws it (`packages/catalog/lib/src/presentation/widgets/vendor_hours_block.dart:111-117`). A late-night pharmacy is a matter of typing its hours correctly, not of code.

What is missing is the nudge: "closes in 20 minutes" at the moment it matters. I could not find that in `main` at `9a9e347` (section 5), so this plan does not depend on it. If it lands, it helps a pharmacy more than any other kind and needs nothing pharmacy-specific.

### 2.4 The notice on the page

`vendors.description` exists and nothing draws it; the Mart plan proposed `notice_i18n` for exactly this. A pharmacy needs one line in both languages, written by an admin, saying what the shop does and does not sell. That is one column, one read, one widget, and it is the customer-facing half of section 3.

### 2.5 Item identity: optional, and not in phase 1

`items.attributes` jsonb exists (`0004_catalog.sql:26`) and nothing writes it, and `vendor_types.item_attributes_schema` was built to validate it and is read by nothing (`0003_vendors.sql:8` is its only occurrence). Brand, pack size and form would live there. None of it is needed for a shelf of shampoo, diapers, baby formula and first-aid supplies, where the name and the photo carry the item. Barcode scanning needs a camera package, which is a new dependency and your approval, not mine. Leave all of it to a later phase.

---

## 3. The rule: a health product, not a medicine

### 3.1 Why the line is where it is

The distinction is not "OTC versus prescription". It is **health product versus medicine**, because a medicine needs a pharmacy's licence to dispense and a health product does not:

- Medicine is dispensed by a licensed pharmacy under a pharmacist under `Law 127 of 1955`; art 32 bars dispensing a medicine prepared in the pharmacy without a prescription. https://fahmqanon.com/laws/127-1955/74
- The Egyptian Drug Authority said in February 2026 that no pharmacy or app is licensed or permitted by it to sell medicines, and that any app asking users to send prescription photos or ID cards is not legally permitted. https://www.vetogate.com/5589472 Its chairman said the same in August 2024: online sale of medicine is not allowed at all. https://www.youm7.com/story/2024/8/1/%D8%B1%D8%A6%D9%8A%D8%B3-%D9%87%D9%8A%D8%A6%D8%A9-%D8%A7%D9%84%D8%AF%D9%88%D8%A7%D8%A1-%D8%A7%D9%84%D8%A8%D9%8A%D8%B9-%D8%A7%D9%84%D8%A5%D9%84%D9%83%D8%AA%D8%B1%D9%88%D9%86%D9%89-%D9%84%D9%84%D8%AF%D9%88%D8%A7%D8%A1-%D8%BA%D9%8A%D8%B1-%D9%85%D8%B3%D9%85%D9%88%D8%AD-%D8%A8%D8%A9-%D8%AD%D8%B1%D8%B5%D8%A7/6659693
- A platform that is not itself a licensed pharmacy is not authorised to sell medicines, and the Pharmacists Syndicate has litigated it: Sehtak was fined and closed in 2021. https://adsero.me/e-pharmacies-and-egyptian-law-understanding-the-major-legal-risks-and-regulatory-concerns/
- A draft replacement law would allow online trade in medical products only through a licensed public pharmacy with prior EDA approval. Reported July 2025, not verified as passed. https://www.cairo24.com/2245489

The apps that do sell medicine, Chefaa and Yodawy, route every order to a licensed pharmacy that dispenses it. The app never sells. That is the same line this plan draws, one step further back: Marketak lists shelf goods, and no medicine is in the catalogue at all.

### 3.2 The rule in a vendor's words

Something a pharmacy owner can read once and follow:

> You may list anything a customer can pick off your shelf and use without asking a pharmacist first: skincare and cosmetics, personal care, baby care, first aid and wound care, hygiene, and household health supplies. You may not list any medicine, anything with an EDA medicine registration number on the box, anything that needs a prescription or a pharmacist's advice to use, and anything that must be kept cold. If you are not sure about an item, ask before you list it. A listing that breaks this rule is removed and the shop is suspended.

That paragraph goes three places: the onboarding sheet in 3.3, the vendor dashboard's add-item screen, and the notice on the shop page in 2.4.

### 3.3 Where it is enforced

Three gates, and the honest one is the middle:

1. **Onboarding.** A signed declaration with the vendor, and the pharmacy licence and commercial registry on file. A paper step, done by you, and the only gate that can be checked against a real licence.
2. **The approval queue.** Every item a vendor adds or edits goes live only after an admin approves it (`item_edits`, `supabase/migrations/0032_approve_item_edit.sql`, and `AGENTS.md` rule 6). Two vendor writes skip the queue, the sold-out switch and the item photo, and neither can introduce a new item. **So every product a pharmacy lists is already reviewed by you before a customer sees it.** That is the enforcement, and it needs no new code: it needs the rule written where the reviewer reads it.
3. **The dashboard copy.** The rule in 3.2 sits above the add-item form, in both languages, so the vendor knows the answer before submitting.

What the app cannot do, and should not pretend to: read an Arabic box and decide whether it is a medicine. A keyword filter over item names would catch "أموكسيل" and miss the same product spelled differently, and a filter that misses is worse than a rule with a human behind it.

---

## 4. Phases and time

| # | Phase | What ships | Needs |
| --- | --- | --- | --- |
| 0 | The kind | The `vendor_types` row, the subtitle, the placeholder glyph, the notice column, and the five documents in section 0 | your word on the reversal |
| 1 | One pharmacy, end to end | A real pharmacy onboarded, its shelf listed through the approval queue, orders, riders, cash at the door | 0 |
| 2 | Later | A count on items, item attributes, several pharmacies, "closes soon" if it lands | 1 |

### Phase 0 and 1 together: 1 to 2 days

That is not a typo. Everything a pharmacy needs to trade already exists: the vendor row, the branch, the hours, the dashboard login, the menu, the approval queue, the cart, checkout, the order flow, the rider board, the ledger. Phase 0 adds a row, a subtitle, one glyph and one column, and the documents. Phase 1 is onboarding and copy, not code.

What the time actually buys:

- The migration, its test, and the golden for the new card in both languages.
- The notice column, its read through the vendor card function, and the widget on the shop page in both languages, with a golden.
- The rule text in three places, both languages.
- The five document changes in section 0.

Every PR costs about 15 minutes of CI before the next may start, because `flutter-tests` is one serial job that gates every merge, so the wall clock is longer than the work.

### What each side sees at the end of phase 1

- **Customer:** a pharmacy card on home, a shop page with its hours and its notice, health products they can buy, and an item that stops being buyable the moment the shop marks it out.
- **Vendor:** the same dashboard every shop has, with the listing rule on the add-item screen.
- **Rider:** an ordinary shop with a counter.
- **Admin:** an ordinary vendor row, every item reviewed before it goes live, and a licence note in the description.
- **Money:** unchanged. An order from a pharmacy is an ordinary cash order.

### What is still missing at the end of it

No count on items, no barcodes, no brand or pack fields, no refills, and no medicine of any kind. The first three are optional later; the last one is the decision.

---

## 5. What I could not verify

1. **The closing-soon line.** I read `main` at `9a9e347`, where the vendor page returns the week and the hours block draws it, but found nothing named closing-soon. It is probably on a branch that had not merged when I cloned. Nothing in this plan depends on it.
2. **Whether the draft pharmacy practice law passed.** The most recent guide I could read, updated 13 December 2026, still says there is no e-pharmacy licence. https://egy.trw.co/online-pharmacy-rules-in-egypt/ I found no gazette confirmation either way.
3. **Whether EDA has said anything newer than February 2026.** That statement is the most recent official position I could read.
4. **Which specific product categories a pharmacy in Al Arish will actually want to list.** That is a conversation with the pharmacy, not a repo question, and it decides whether section 3.2's list is complete.

---

## 6. What happens next

1. Your yes to section 0, because the spec, the rule and both listings move with it.
2. Phase 0 as its own PR: one migration, one glyph, one subtitle, one notice column, five documents. Small enough to read in one sitting, and the only thing a customer sees is a fifth card on home.
3. Then one real pharmacy onboarded on the test project, and the shelf listed through the approval queue.
