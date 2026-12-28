# Plan v1: voice search and voice ordering, on the phone

Written 29 December 2026 against `main` at commit `8216757c` (283 files in `supabase/migrations`, highest number 0366). Nothing below is built, and the commit that carries this document changes no code.

You asked how to add a voice feature, search or ordering, that stays local, transcribes and parses offline. This is that plan. It is written to be decided, not admired: the shape first, the technology second, and every place where the honest answer is "this is the risky part" says so.

**The short answer.** Understanding the words needs no AI at all. It needs a word list and a bilingual food dictionary, which is a spreadsheet, not a model. Hearing the words offline does need a model on the phone: about 73 MB of one, downloaded once. The search half can be built and shipped before the microphone exists, and it makes typed search better on its own. The ordering half has to end at a confirm button, because a misheard order costs real money and everything here is cash on delivery. Nothing about this costs money per use, and once the model is on the phone no recording leaves it.

---

## 1. What the app does today, read in the code

| What | Where it is today |
| --- | --- |
| Search is a database call, not a local thing | `search_dishes`, `supabase/migrations/0078_search_dishes.sql`, called by `packages/catalog/lib/src/data/supabase_dish_search_repository.dart` |
| It folds Arabic letters before matching | `search_norm` (same migration): lower case, marks and tatweel dropped, أ إ آ to ا, ى to ي, ة to ه |
| Every typed word must appear in the dish name, the shop name or the category name | `0078_search_dishes.sql`, the `not exists (... strpos ...)` clause. Description, dialect words and plurals are **not** searched |
| Fewer than two letters asks nothing | `search_view_model.dart`, `hasQuery`; and `length(q.norm) >= 2` in the function |
| The screen | `packages/catalog/lib/src/presentation/search_screen.dart`, opened from the bar in `widgets/home_search_bar.dart` |
| The phone keeps the shops, not the items | `prefs_home_cache.dart` + `home_cache_json.dart`: shops, browse cards, address line, cart count. No items |
| Opening a shop reads its menu live | `catalog_gateway.dart` → `vendorMenu(vendorId)` (`0052_vendor_menu.sql`), a page at a time |
| Items carry a name and a description in both languages, plus choices | `items.name` / `items.description` jsonb (`0004_catalog.sql`), choices in `item_options.dart` |
| The cart already survives a restart | `persistent_cart_repository.dart` |
| There is no speech, audio or voice code anywhere | grep over `app/` and `packages/`: the only "voice" hits are comments about the app's writing voice |
| There is no microphone permission | `app/android/app/src/main/AndroidManifest.xml`: internet, location, notifications |
| There is no synonym or alias table anywhere | grep over `supabase/migrations`: none |
| Voice is not in the spec | `docs/spec-v3.1.md` never mentions it, so the questions in section 9 are decisions, not assumptions |

Two things follow from that table. First, **search today is online by design**: with no signal it fails, it does not fall back to anything. Second, **the app already has the vocabulary problem without voice**: a customer who types طماطم gets nothing from a shop that wrote "Tomatoes", and no amount of microphone fixes that.

---

## 2. Three jobs, three different answers

| Job | What it really is | Does it need AI? |
| --- | --- | --- |
| Hearing the words | A speech model on the phone turning 3 seconds of audio into text | Yes, and it is the only part that does |
| Understanding for search | Turning that text into the same words the catalogue already uses, in both languages | No. A word list and a dictionary |
| Understanding for ordering | Pulling out item, quantity and choices, then asking the customer to confirm | No. Plain rules, and a tap |

Keeping them apart is the whole plan. It means the two cheap parts can ship without the expensive one, and if the model turns out weak on Egyptian dialect, the dictionary and the offline word list still earn their place.

---

## 3. Hearing the words: the risky part

### The options, with real numbers

| Option | Size on the phone | Offline, honestly | Egyptian Arabic |
| --- | --- | --- | --- |
| The phone's own recogniser (Google on Android, Apple on iOS) through a Flutter plugin | 0 MB | Only if the phone already has Google's Arabic offline pack downloaded, which most phones do not. Forcing Arabic on-device has been unreliable in the plugin we would use | Good when online. Unpredictable offline |
| Whisper, small enough for a phone | 31 MB (tiny, compressed) to 78 MB (base, compressed) | Yes | Weak. Trained mostly on clear, formal Arabic; a Cairo food order is neither |
| An Arabic-only streaming model, run by `sherpa_onnx` (a Flutter package, Android and iOS) | **72.7 MB** (int8, streaming) | Yes, fully | The best of these per megabyte. Already used as the on-device fallback in a shipping Arabic app |
| A larger Arabic model, non-streaming (`sherpa-onnx-moonshine-base-ar`, quantised) | 135 MB | Yes | Likely more accurate; waits until you stop talking, and twice the download |
| Vosk Arabic | 318 MB | Yes | Too big to ask anyone to download for a search box |

Sources: whisper.cpp's own model table (75/31/57/78 MiB for tiny and base); `k2-fsa` sherpa documentation for the two Arabic models (135 MB total, and the 72.7 MB streaming export, whose model card says the Natlu app uses it as the on-device fallback for slower phones - a claim from that card, not something I measured); Vosk's own model list (318 MB); and the `speech_to_text` README and issue tracker for the on-device caveats.

### What I would pick, and why

**Ship the 72.7 MB streaming Arabic model with `sherpa_onnx`.** Reasons, in order: it works with no network at all, which is what you asked for; it is Arabic-only, so it is not spending its size on 98 other languages; it streams, so the words appear while the customer is still talking, which is the difference between a search box and a phone call; and the package already supports both stores, so we are not writing native code from zero.

**What it costs:** about 3 to 4 weeks for one person, including the microphone, the download screen, and testing on cheap Android phones, which is where this either works or does not.

**The fallback ladder** (a device must never show a dead microphone):

1. Model present → offline recognition, no network, nothing leaves the phone.
2. No model, but online → offer the one-time download ("تحميل البحث بالصوت، ٧٣ ميجا"), and meanwhile use the phone's own recogniser if it has Arabic.
3. No model, no network → the microphone is hidden, not greyed out. Typing works as it does today.

**Two constraints that come from the repo, not from me:**

- **This cannot go out as an over-the-air patch.** It adds native code and a microphone permission, and `docs/ota-updates.md` says both need a store release. So the first version lands with a store submission, and only later changes to it can be patched.
- **Play's limits are not the problem, but the warning is.** `docs/mobile-release.md` records the 500 MB base-module limit and the "large download" notice above 200 MB. 73 MB fits comfortably, but as a **separate on-demand download** rather than inside the app, so a customer who never uses voice never pays for it in data. iOS has the same mechanism (on-demand resources).

---

## 4. Understanding the words for search: no AI

### The rule

Take what was heard, fold it exactly the way the database already folds typed text (`search_norm`), and match its words against **a word list that belongs to each item**. One item, many words, both languages, in one place.

### What has to exist in the data

1. **A word list per item**, in the database: the item's name words in Arabic and English, its category, its shop's name, the useful words of its description, and its aliases. The repo already does exactly this shape for the shared item library (`library_product_words`, `0330_the_library_searches_any_word.sql`, and the prefix index that `0333` taught the search to actually use). Copy that shape; do not invent a second one.
2. **A bilingual food dictionary**: a small table of terms, not a model. طماطم ↔ tomato, بطاطس ↔ potato/fries, كفتة ↔ kofta, شيش ↔ shish, جبنة ↔ cheese, فراخ ↔ chicken. A few hundred rows covers a catalogue of this size completely. This is the piece that makes "طماطم" find "Tomatoes" and it is also the piece that makes typed search work in the other language.
3. **An alias field per item**, so a shop can add the word its customers actually use for its dish, and its own spelling. This is the only new thing a vendor ever sees.
4. **Plurals and dialect, as rows, not as a stemmer.** Arabic plurals are irregular (طماطم، طماطمة، بندورة), so they go in the dictionary as separate words pointing at one term. One cheap rule on top: strip the common endings ات، ين، ون، ها before the lookup, then try again.
5. **Mixed Arabic and English in one sentence** is the normal way people speak here, so both scripts go into the same word list, and the dictionary carries the transliterations (pizza ↔ بيتزا, kofta ↔ كفتة). Most item names already carry the Latin word inside the Arabic one, which helps more than it sounds.

### What changes, and what does not

- **Ranking does not change.** Dishes whose own name starts with the words come first, then other matches, open shops before closed, cheaper first. That is `0078` today and it is a good rule; voice only feeds it better words.
- **The screen does not change.** Same search screen, same results, same tap to open the shop. The microphone is one more way into the box.
- **This half is worth building even if voice never ships.** It is what makes "طماطم" work today.

---

## 5. Understanding the words for ordering

### What it pulls out

| Piece | How | Where it goes wrong |
| --- | --- | --- |
| The item | Matched against **the menu of the shop the customer is already on**, never the whole catalogue | Two dishes match; the shop is closed; the item is sold out |
| The quantity | واحد، اتنين، تلاتة، ٢، "كيلو"، "نص" | "اتنين كفتة وواحد رز" is two lines, not one |
| The choices | "من غير بصل" → leave that choice off; "زيادة جبنة" → add the extra | A required choice nobody mentioned (size, how it is cooked) |
| The address | Only from the customer's **saved addresses, by name** ("البيت"، "الشغل") | Never from a spoken street. An address heard wrong is a delivery to the wrong door |

### Where it must stop

**At a confirm sheet, every time.** What it heard, as lines: item, quantity, choices, the price the server will charge. Two buttons: add, or fix it. Nothing reaches the cart without that tap.

Why so strict: cash on delivery means there is no refund to fall back on, a wrong item is a wasted trip for the rider, and a customer who has to argue about an order he did not say stops using voice for good. One extra tap is cheap; one wrong order is not.

The three cases it must handle out loud, not by guessing:

- **Two items match** → show both on the sheet, customer picks. Never pick the cheaper one silently.
- **Nothing matches** → say what it heard, then show the normal search results for it. The customer can see the shop's own spelling.
- **A required choice is missing** → open the normal item page with the choices, the way tapping the dish does today.

### What it will not do in the first version

- **Order across several shops in one sentence.** One shop, one order, because that is the screen the customer is on. (The cart can already mix shops up to the limit in settings; spoken mixing is a different feature.)
- **Place the order by voice.** It fills the cart. Placing stays a tap, because that is the step where money and an address are committed.
- **Substitute.** If the dish is out, it says so. It does not offer "something similar".

### Offline ordering, honestly

You can build the cart with no signal. You cannot place an order with no signal: `place_order` is a server call, and the server is the only thing allowed to price a cart. So "offline ordering" means: the lines are ready when the signal comes back, and the app says that in one line rather than pretending the order went through. Prices and availability are re-checked at that moment, exactly as they are today.

---

## 6. What stays on the phone, and where offline breaks

**On the phone:** the 73 MB model, the item word list (195 items in the test project today; even a few thousand at launch stays well under 1 MB), and the cart that is already kept there.

**Not on the phone, and cannot be:**

| Thing | Why | What the customer sees |
| --- | --- | --- |
| Placing an order | Money, address and stock are decided on the server | "هيتبعت أول ما النت يرجع" |
| Prices and availability as truth | A shop changes a price and the phone is a day old | The cart re-prices on the server; the spoken price is a hint |
| A shop that closed an hour ago | Opening hours move | The shop's own state wins, as it does today |
| Photos | They are files, not words | The placeholder, as today |
| A customer who has never opened the app | No model, no word list, nothing to match against | Voice appears after the first online visit, not before |

**Staleness is shown, not hidden.** The home screen already does this for the shops it keeps (`home_cache_keeper.dart`, `CachedHome.ageAt`); the word list carries the same date and the search screen says "as of yesterday" when it is old.

---

## 7. The order to build it in

| # | Phase | What it buys | Estimate |
| --- | --- | --- | --- |
| 1 | Words in the database: the word list, the dictionary, the alias field; the existing search reads them. Admin screen to curate the dictionary and to see what people searched and found nothing | Typed search works in both languages, and طماطم finds Tomatoes. **No microphone yet** | 2 to 3 weeks |
| 2 | The word list kept on the phone, and search that answers from it with no signal, saying how old it is | Search that works in a lift, a basement, or with no data | 1 to 2 weeks |
| 3 | The microphone: model, download screen, permission, and it fills the search box. Nothing else | Voice search, end to end, offline | 3 to 4 weeks |
| 4 | Ordering: the parse and the confirm sheet, on the shop page only | "اطلب اتنين كفتة من غير بصل" | 2 to 3 weeks |
| 5 | Later: the Mart and groceries, when they exist | "طماطم كيلو" becomes a real line, which is the request that started this | with the Mart |

Phases 1 and 2 are worth having on their own, and they are the ones that make phase 3 accurate: a model that hears "طماطم" correctly is useless if nothing in the catalogue answers to it.

**Who else this touches** (the repo rule: four sides, and the money):

- **Vendor:** one new field, the alias words for their dishes. Nothing else, and nothing they must fill in.
- **Admin:** one screen, the dictionary, plus the list of voice searches that found nothing, which is how the dictionary grows without guessing.
- **Rider:** nothing.
- **Money:** nothing per use. Every search and every recognition happens on the customer's phone, so there is no bill that grows with usage, unlike a cloud recogniser. The cost is one download per customer.

---

## 8. What I could not check, and where I am guessing

1. **How well any of these models hears an Egyptian food order.** No document can tell you that. It has to be measured on about 50 real recordings (names of dishes, quantities, "من غير", a street name) before phase 3 is built, and if the best model is not good enough, phases 1 and 2 still stand and the microphone waits.
2. **Whether the phones your customers carry have Google's Arabic offline pack.** Unknown, which is exactly why the phone's own recogniser is the fallback and not the plan.
3. **iOS.** The same model runs on iPhone, but I did not verify App Store review for a downloaded model, nor the size of the on-demand resource limit. That check belongs in phase 3, before the iOS build.
4. **The app's current download size.** I did not measure it, so I cannot say whether adding 73 MB would cross Play's 200 MB "large download" notice. If it would, the on-demand download in section 3 is what keeps us under it.
5. **Whether a smaller Arabic model exists that is good enough.** The 72.7 MB one is the smallest I found that is Arabic-only and streams. If phase 3's recordings say it is not accurate enough, the next step is the 135 MB one, not a rewrite.
6. **The licence of the model file itself.** The `sherpa_onnx` code is Apache-2.0, but the Arabic weights carry their own licence, which I did not read. AGENTS.md says to check a dependency's licence before adding it, so that check opens phase 3 and can change which model we ship.
7. No prices were checked for anything here, because nothing here is paid per use.

---

## 9. Questions for you, one word each

1. **Offline, or online is fine?** Offline costs 73 MB per customer and 3 to 4 weeks. Online is a smaller build and better Arabic, but it breaks in a basement and sends the recording to Google or Apple. → *offline / online*
2. **The model downloaded on first use, or inside the app?** → *download / inside*
3. **Where does the microphone live: the home bar, the search screen, or both?** → *home / search / both*
4. **Voice ordering in the first version, or search only first?** → *both / search*
5. **Who writes the extra words: you in the admin console, or the vendor in their dashboard?** → *admin / vendor*
6. **Arabic speech only, or Arabic and English speech?** English speech is a second model and roughly doubles the download. → *arabic / both*
7. **Android first, or both stores together?** → *android / both*

---

## Appendix: the technical names, for whoever builds it

Not needed to decide anything above.

| Piece | Name |
| --- | --- |
| Speech on the phone | `sherpa_onnx` 2.0.4 (pub.dev), Android arm64/arm32/x64 and iOS arm64, Apache-2.0 code; model `zipformer_p_arabic_v3` int8 streaming export, 72,705,335 bytes (weights licence unchecked) |
| Larger Arabic alternative | `sherpa-onnx-moonshine-base-ar-quantized-2026-02-27`, 135 MB total |
| Smaller but weaker alternative | whisper.cpp `ggml-tiny-q5_1` 31 MiB, `ggml-base-q5_1` 57 MiB |
| Phone's own recogniser | `speech_to_text` (Android `SpeechRecognizer`, iOS `SFSpeechRecognizer`), `onDevice: true` |
| New module | `packages/voice`, per AGENTS.md Rule 1, depending on `core` and `catalog`'s public API only |
| New tables | `item_words` (word list, shaped like `library_product_words`), `food_terms` (the bilingual dictionary), `item_aliases`; RLS and tests before any client reads them |
| Search function | one function over `item_words`, same folding as `search_norm`, same ranking as `0078` |
| Settings | `voice_search_enabled` in `settings` (`0010_settings.sql`), per AGENTS.md Rule 5, off until you turn it on |
| Microphone permission | `RECORD_AUDIO` in `app/android/.../AndroidManifest.xml`, `NSMicrophoneUsageDescription` in `Info.plist`; both force a store release |
| Where the mic attaches | `widgets/home_search_bar.dart`, `search_screen.dart`; the parse writes through `vendor_view_model.dart`'s `addToCart`; the confirm sheet is a new widget in `shared_ui` |
