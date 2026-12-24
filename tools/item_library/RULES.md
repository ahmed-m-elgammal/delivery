# Catalog library: how the cleaning works

Rerun everything with:

```
python3 run_library.py --zip /path/catalog.zip --work ./work --out ./out
```

About 1 minute on one core, no network, no database. Reads the zip, writes only under `--work` and `--out`.
Outputs: `products.csv` (one row per product), `sections.csv` (the 41 sections), `english_fixes.csv` (every product whose English was filled, left blank or flagged).

Files:
- `run_library.py` - driver: reads photo sizes from the zip index, unpacks `catalog.csv`, `catalog.json` and `stores_catalog/`, then runs the three steps.
- `shops.py` - types each of the 252 shops.
- `rows.py` - writes one row per item of the kept shops (`work/rows_all.tsv`, 14 columns).
- `sections_map.py` - the 41-section tree, its keyword rules and the packaged/not-packaged flag per section.
- `build_products.py` - packaged test, photo test, dedupe, English repair, price hint, the three CSVs.

Input shape: 252 shop files under `stores_catalog/stores/<city>/<key>.json`, each with `groups`, `categories` (sections) and nested `items` (`name_ar`, `name_en`, `price`, optional `sizes`, `image`). Photos are `images_optimized/<hash>.webp` in the same zip.

## Rules that are not obvious from the code

**1. Which shops are kept.** Six types are kept: `grocery`, `dairy`, `roastery` (nuts, spices, herbs, honey, oils), `snacks` (sweets, candy, chocolate, ice cream), `frozen`, `household` (cleaning, paper, household goods). Dropped: cafe/coffee, butcher/poultry/fish, fruit and veg, bakery, pharmacy/cosmetics, juice, toys, other. Current split: 140 kept of 252.

**2. How a shop is typed.** The shop's own description decides first, because it is what the shop calls itself (`description_ar` + `name_ar`, plus `description_en` + `name_en`). The description is split on `- , ، & / | .` into tokens; each token is matched against the keyword lists at the top of `shops.py`. If any token says market/supermarket/grocery (ماركت، سوبر ماركت، هايبر، بقالة، مواد غذائية، سلع غذائية) the shop is `grocery`, even when it also sells dairy or frozen. Otherwise the first type its description declares wins, in the order the keywords are listed. A shop whose name itself contains ماركت/سوبر ماركت/هايبر/بقالة/أسواق is grocery. Only when there is no description at all does the shop's own section names decide (most frequent keyword hit). Two shops have no description; both are typed from their sections.

**3. What makes a row a packaged good.** Two ways in:
- the name states a size, weight, volume or pack count - digits followed by a unit (جم، جرام، كجم، كيلو، لتر، مل، كيس، عبوة، علبة، قطعة، برطمان، باكت، شريط، صندوق، كرتونة، رول، دستة، كوب), also `2×1` style multipliers, bare كيلو/لتر/كجم/جرام, or the English form (`150g`, `1.5 L`, `pack of 6`); or
- the row sits in a section marked packaged in `sections_map.py` (the fourth field of each entry: 1 = packaged section) **and** its name carries no fresh/prepared marker (طازج، مشوي، مطهو، وجبة، ساندوتش، سندوتش، سلطة، طبق، فطار، غداء، عشاء / fresh, grilled, cooked, meal, sandwich, salad).

The second way is why the set is larger than a size-only count: 104,686 rows by stated size, 67,881 more by section, 8,421 rows in kept shops rejected as fresh or prepared.

**4. What counts as a usable photo.** The item has an image, that image is not the placeholder, and the file is at least 2,000 bytes. The placeholder is the file `cbcc5cbb9bf6cc84.webp` (368 bytes) - found because 769 items across the catalog point at that same image. Photo sizes come from the zip index, so nothing has to be unpacked to test them. Rows with no photo, the placeholder, or a file under 2 KB are dropped (18,011 rows).

**5. How duplicates are matched.** Key = normalised Arabic name + its size tokens.
- normalisation: strip diacritics and tatweel; أ إ آ → ا, ى → ي, ة → ه, ؤ → و, ئ → ي; Arabic-Indic digits to ASCII; units written the same way (جرام/جرامات/غرام → جم, كيلو/كيلوجرام/كج → كجم, ملي/مللي → مل, أكياس → كيس, عبوة/عبوة/علب → علبة, قطع/حبات → قطعة); punctuation and all spaces removed.
- size tokens are pulled out separately and appended to the key, so `150 جم` and `150جم` are one product, and `1 لتر` and `2 لتر` are two.
- Two rows merge only when the whole normalised name matches; different wording of the same thing stays separate (deliberate - a wrong merge is worse than a duplicate).
- From each group: Arabic name = the most frequent original spelling; photo = the largest file; price hint = the median of the group's prices, ignoring anything outside 0.5-2,000 EGP; shops = how many distinct shops had it.
- Rows are sorted before grouping so the chosen spelling does not depend on file order.

**6. English repair.** Junk English is: empty, only dots or dashes, containing Arabic letters, or identical to the Arabic. For each product, the valid English names from all its rows are counted and the most common one wins. So a product whose English was junk in one shop gets the English another shop gave the same product (`filled`, 934), and if no shop anywhere has a good English it stays blank (`blank`, 2,918) - nothing is invented. If the Arabic name is itself Latin text, it is used as the English.
Flags (2,775 products) mark English that contradicts the Arabic: a different number in the size (`size differs`, 441), a fruit/flavour/type in the English that the Arabic does not mention (`flavour/type differs`, 2,030), or an English that matches neither its own group nor the Arabic (`english outlier`, 304). Flags do not change the name; they are for review.

**7. The section mapping.** 41 sections in `sections_map.py`, each with Arabic and English name, a packaged flag, and Arabic + English keyword lists. A source section name (2,764 distinct names in the kept shops) is matched by counting keyword hits; longer keywords win ties; keywords of four characters or fewer must match on a word boundary, which is what stops لبن matching بن (coffee). Brand-named sections map directly (كادبوري → chocolate, كيلوجلز → rice, أوكسي → detergent). If a shop's section name gives nothing, the item's own name is matched against the same lists. Anything still unmatched lands in `متنوع / Various` (2,121 products, 4,409 rows) - no product is ever left without a section. `عروض / Offers` (59 products, 101 rows) is the same idea for shop "offer" sections, kept separate because a bundle is not a product.

**7b. What a clean run prints.** 180,988 rows in the kept shops; 159,348 rows given their section from the shop's own section, 10,566 from the item name, 11,074 unresolved; 172,567 packaged rows, 154,556 of them with a usable photo; 94,772 products, 57,012 of them stating a size; 41 sections. (Measured 25 Dec 2026, after the four-character boundary fix in 7c.)

**7c. Short keywords and the article.** A keyword of four characters or fewer has to match as a whole word, not inside a longer one, which is what stops لبان (gum) matching inside البان and ألبان (dairy) - that bug put milk, yogurt and cheese on Candy & sweets and left dairy with nothing. A leading ال is the same word with the article on it, so البيض is بيض and العسل is عسل; without that they fell into Various. Dairy carries البان, ألبان, الالبان, منتجات الألبان, حليب والبان and جبن والبان of its own. `test_sections_map.py` pins both rules and the workflow runs it before the cleaning.

**8. Known limits.**
- The section mapping is a rule-based first pass; a shop's loose section word ("حلو" for a yogurt drink) can put an item in the wrong section. The 41-section tree is the thing to approve before import.
- 37,760 products have no size in the source. They are real packaged goods but a weaker identity (name only).
- Prices are the competitor's, from 24 Dec 2026, in EGP; a hint only.
- No licence came with the file. Names and prices are facts; the photos are the other app's files.

## The numbers, and where they came from

Everything above is measured on one run of this pipeline against the catalog zip on 25 Dec 2026: **94,772 products** on 41 sections, from 180,988 rows in the kept shops, using 56,888 distinct photo files. If a later change moves any of it, rerun and rewrite this section rather than leaving two sets of numbers in one file.

The CSV handed over at 00:44 on 24 Dec had 95,339 products, which is 567 more. Three fixes landed after it was written:

1. Arabic keywords of four characters or fewer now have to match on a word boundary, so لبان (gum) is no longer read inside البان and ألبان (dairy). That moved milk, yogurt and cheese off Candy & sweets and onto dairy, where they belong.
2. A short keyword also matches with a leading ال, so البيض is eggs and العسل is honey instead of falling into Various.
3. `مشروبات` (drinks), `مشروبات باردة` (cold drinks) and `مشروبات ساخنة` (hot drinks) were added as section keywords, which moved about 1,300 rows out of Various.
