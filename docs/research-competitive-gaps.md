# A grocery of your own, and food from women's kitchens

Written 20 December 2026 against `main` at commit `52e7d4d`. Two subjects only: a grocery you buy and sell yourself, and food cooked in someone's home. Ordering, carts, search, ratings, loyalty, payments, rider assignment and promotions are out of scope on purpose.

Every competitor claim has its link. Every "Marketak has" claim names a file. Where I could not find something, I say so instead of guessing.

## The one screen

The gaps, in the order they can hurt you.

1. **A mom's home address and phone number are readable by any customer today.** Every branch row is public, and the home list hands the address, the phones and a map pin to the app with no login. Fix before the first mom signs. Nothing else here is as urgent, because this one cannot be undone once a customer has seen it.
2. **Your Mart cannot count stock.** Nothing in the database holds a quantity. A grocery that cannot count oversells, and then a rider stands at a door with half a bag.
3. **Nothing handles "we ran out of that".** Groceries miss items on 2% to 22% of orders depending on how the stock is held. You have no flow for a missing line at all.
4. **A grocery cannot sell by the kilo.** Items sold by weight are dropped from your menu and refused at checkout. Fresh produce is a large part of what a small grocery sells.
5. **A home kitchen has no trust mark.** The one Cairo operator taking this seriously verifies every kitchen on video and shows a badge. You have nothing, so a customer cannot tell a real kitchen from a stranger's.
6. **The licence question has no answer, and the inspector changed hands this year.** Egypt has no home-kitchen licence. The food authority took over all food inspection on 1 January 2026, then spent the first half of the year fighting the Health Ministry over who owns it.
7. **A home cook cannot cook on demand.** You only sell "now". A woman cooking portions needs the order before she starts, and there is no way to give her one.

**Do not copy:** a range of 6,000 to 8,000 products, dark stores, a 15-minute promise, a subscription, own-brand lines, ad tech, or a wallet. Every one of those needs a city of millions, a warehouse and a marketing budget.

**Where you are ahead:** nobody with a real app serves your town at all; a mom gets a normal checkout and your own rider instead of a chat thread; and your privacy rule can live in the database instead of in a screen.

## What I compared, and how far to trust it

**First-party grocery:** talabat mart (their own stores), Breadfast (their own production and stores), Rabbit (own micro-stores), and InstaShop as the contrast case, because it holds no stock and sends a picker into someone else's shop.

**Home-cooked food, Egypt:** Tablya, Akla Bety, Tabbakha, Homakl, Lammma. **The Gulf:** Jood, Nafas, Meraki and Neema in Saudi, Toque in Qatar, and talabat's own home-cook route in Ras Al Khaimah.

How I got this: app store listings, their own websites, their investor material, Egyptian and Gulf press, and one 500-order grocery study of ten Cairo platforms. I did not have access to any of their dashboards, and I did not order from them. Treat the numbers as their numbers, not as measurements I made.

## The gaps, in the order they can hurt you

### 1. A mom's home address is readable by every customer today

**What the ones who do this well show.** Homakl, a Cairo home-cook app, sells on trust rather than on address: every kitchen records a walkthrough of itself on video, the team reviews it, and a verified kitchen carries a badge the customer can see. Photos are reviewed before they go live, and the app delivers the food itself ([homakl.com](https://homakl.com/)). Tablya takes the opposite approach and stays light: a cook opens a kitchen, sets her own menu and prices, and the customer chats with her to order ([Stringers on Tablya](https://stringers.io/en/apps/ios_6794864990.html), [Play listing](https://play.google.com/store/apps/details?id=com.tablya.app)).

**What you have.** Right now, if a mom were a vendor, her branch row would be public: `branches_read` allows every row to every caller, guests included (`supabase/migrations/0017_rls.sql:87`), and a branch row holds her address, her phone numbers and her map point (`supabase/migrations/0003_vendors.sql:44-55`). The home list returns `branch_address`, `branch_phones`, `lat` and `lon` on every card (`supabase/migrations/0228_vendor_map_points.sql:42-44`), and the app reads that row for the vendor page (`packages/catalog/lib/src/data/supabase_catalog_gateway.dart:82-88`). Your own plan says this and puts the fix first: hide the branch row for a home kitchen, return null for those fields, and test it in SQL (`docs/plan-mart-and-home-kitchen-v1.md`, section 2.1 and step 1).

**What it costs you.** In a town this size, one screenshot of a woman's home address in a group chat ends the category, and it is the kind of thing that travels. It is also the one mistake here that a policy cannot fix afterwards. The rider still gets her door through a function that reads it for him (`supabase/migrations/0084_rider_order_functions.sql:33`), which is the right split: the rider needs it, the customer does not.

**Before or after launch.** Before. Before the first mom is onboarded, not before the app is published. It is step 1 of your own plan, and it is right to be first.

### 2. The Mart cannot count stock

**What they do.** The reason a first-party grocery beats a shop app on accuracy is structural, not clever: a dark store holds stock that only online orders can take, so the number in the app matches the shelf. A study of 500 orders across ten Cairo platforms measured 2% to 4% missing items and 98% to 99% order accuracy for the dedicated dark stores, against 12% to 22% missing for supermarket apps selling from the same shelves as walk-in customers ([The Consultants MEA, 2026](https://theconsultantsmea.com/insights/online-grocery-delivery-greater-cairo-2026)). Breadfast runs 47 small fulfilment centres, each holding 6,000 to 7,000 products, picked and packed in about five minutes ([Sacra](https://sacra.com/c/breadfast/)). Rabbit claims 8,000 products in about 15 minutes ([rabbitmart.com](https://www.rabbitmart.com/)).

**What you have.** No count anywhere. `items` holds a name, a price, an availability switch and a sold-by-weight flag, and no quantity (`supabase/migrations/0004_catalog.sql:15-32`). The only thing called stock is the sold-out switch, and the repo says so in words: "Stock stays the one instant switch (0052), and this is not stock" (`supabase/migrations/0118_vendor_item_needs_preparation.sql:13-16`). Your plan proposes `items.stock_qty` plus an append-only movement table, so a purchase is a row with a cost and a count falls out of it (`docs/plan-mart-and-home-kitchen-v1.md`, step 3).

**What it costs you.** The first week, the Mart sells ten bags of rice it does not have. That is not a bug report, it is a phone call to a customer who already agreed to pay cash, and in your model a customer who refuses the bag gets a refusal flag and a debt (`supabase/migrations/0016_status_and_refusal_triggers.sql`, `0064_refusal_ledger_trigger.sql`). So a stock error turns into you penalising a customer for your own mistake. That is the failure worth designing out.

**Before or after launch.** Before the Mart opens to customers. It is the smallest of the three Mart builds and it protects the other two.

### 3. Nothing handles "we ran out of that"

**What they do.** Every grocery has a missing-item protocol, and the good ones decide it in the app rather than at the door. talabat mart prompts the customer in the app with a timer that resolves the item if nobody answers, and credits the wallet immediately. Breadfast and Rabbit rarely need to substitute at all and credit the wallet instantly when they do. The supermarket apps that phone the customer are judged medium friction, and the ones that substitute without asking are judged high friction ([The Consultants MEA, 2026](https://theconsultantsmea.com/insights/online-grocery-delivery-greater-cairo-2026)).

**What you have.** Nothing. The setting for it is seeded and read by nothing, and a single line can only disappear when the whole order is cancelled: `unavailable_item_cancel_min` has no reader and `order_items.cancelled_at` is only ever set by a whole-order cancel (`docs/open-items.md`, item 3, with the lines). There is no substitution idea anywhere in the schema, and there is no wallet to credit, because cash on delivery is a rule (`AGENTS.md`, Rule 6).

**What it costs you.** With no wallet and no card, the honest fallback is the one your competitors avoid: a call from the rider at the door, then a hand-adjusted bill in cash. That is survivable for one item on one order. It is not survivable as the everyday path for a grocery, and it is the moment a customer decides the app is unreliable. The cheapest version that works for you is not substitution, it is a straight cancel: the shop marks the line out, the customer gets a push, the line drops off the bill and the total is recalculated before the rider leaves. Your push writer already exists (`supabase/migrations/0047_push_notifications.sql`).

**Before or after launch.** Before the Mart opens. Not before the restaurants launch, because a restaurant that runs out can call, and a grocery cannot.

### 4. Nothing lets a grocery sell by the kilo

**What they do.** Fresh produce, meat and deli are part of every grocery basket. The Cairo study put three fresh produce items in every one of its 500 baskets precisely because produce is where customers judge a grocery, and produce is sold by weight ([The Consultants MEA, 2026](https://theconsultantsmea.com/insights/online-grocery-delivery-greater-cairo-2026)). Breadfast leads its own pitch with fruit and vegetables picked fresh daily ([breadfast.com](https://breadfast.com/)).

**What you have.** The schema is there and the flow is not. `items` carries `sold_by_weight` and `price_per_kg` (`supabase/migrations/0004_catalog.sql:15-32`), the customer catalog silently drops every such item (`packages/catalog/lib/src/data/catalog_mapper.dart:83-93`), and if one reaches checkout the server refuses the whole order with `place_order:weight_item_not_supported` (`supabase/migrations/0119_auto_accept_parts_without_preparation.sql:144`). Your open items already call this the thing that "bites hardest on the market and supermarket vendor types" (`docs/open-items.md`, item 2).

**What it costs you.** A Mart that cannot sell a kilo of tomatoes is a convenience shelf, not the grocery a student or a worker shops at. If you open it that way, the first thing a customer looks for is missing, and the second visit does not happen.

**Before or after launch.** Two honest choices. Build the weight flow before the Mart opens, or open the Mart with packaged goods only and say so on the shop's own page. What you cannot do is open it looking like a grocery while the produce aisle is empty and the app refuses the order at checkout.

### 5. A home kitchen has no trust mark

**What they do.** Homakl again, because it is the only operator I found that treats this as product rather than paperwork: a video walkthrough of the kitchen, reviewed by the team, a badge on the profile, photos reviewed before they go live, and payouts weekly ([homakl.com](https://homakl.com/)). Akla Bety, an older Cairo operator, sells the same idea in words: it says it guarantees quality and cleanliness by closely monitoring its partners, and it used a third-party courier for delivery ([aklabety.com](https://www.aklabety.com/), [Al Borsa, 2017](https://alborsaanews.com/2016/07/13/865914)). In Saudi the trust is issued by the state instead: a cook holds a productive-family licence and the app can say so ([my.gov.sa](https://my.gov.sa/ar/services/508930)).

**What you have.** No idea of a verified kitchen anywhere in the repo. A vendor's only credentials are that an admin created it (`admin_create_vendor`, `supabase/migrations/0055_admin_vendor_management.sql:6-31`) and that an admin approves its menu edits (`supabase/migrations/0032_approve_item_edit.sql`). There is no photo of a kitchen, no checklist, no badge, and nowhere to store any of it.

**What it costs you.** A home kitchen's whole proposition is "a real woman, a real kitchen". The customer can see neither, so your only defence against a bad kitchen is your own judgement before onboarding, and your only defence after a bad meal is that you know her. In one town, one bad meal is a story that reaches every student before lunch. A video walkthrough and a badge cost you a form and an hour a week, and they are the cheapest item in this document.

**Before or after launch.** Before the first mom. Do it by hand at first: she sends a video, you watch it, you tick a checklist, you set a flag that draws a badge. You do not need a new screen to start.

### 6. The licence question has no answer, and the inspector changed hands this year

This is the part where a real example is worth more than an opinion, so here is what the evidence shows.

**Egypt has no home-kitchen licence.** The National Food Safety Authority (NFSA, created by Law 1 of 2017) licenses food establishments, and its rules require a food handling licence before a product is offered for sale ([NFSA board decree 11/2020, art. 4](https://nfsa.gov.eg/Images/App_PP/DeskTop/App_Web/1/MyWebMedia/PDF1/%D9%82%D8%B1%D8%A7%D8%B1%20%D9%85%D8%AC%D9%84%D8%B3%20%D8%A7%D9%84%D8%A5%D8%AF%D8%A7%D8%B1%D8%A9%20%D8%B1%D9%82%D9%85%2011%20%D9%84%D8%B3%D9%86%D8%A9%202020%20%D8%A7%D8%B4%D8%AA%D8%B1%D8%A7%D8%B7%D8%A7%D8%AA%20%D8%B3%D9%84%D8%A7%D9%85%D8%A9%20%D8%A7%D9%84%D8%BA%D8%B0%D8%A7%D8%A1%20%D9%81%D9%8A%20%D8%A7%D9%84%D9%85%D9%86%D8%B4%D8%A2%D8%AA%20%D8%A7%D9%84%D8%BA%D8%B0%D8%A7%D8%A6%D9%8A%D8%A9.pdf)). I found no home-kitchen category in it. The clearest evidence that the category does not exist is that people are still asking for it to be invented: a proposal at the Egypt 2026 national forum asks for a "kitchen safety certificate", one field visit and a free digital licence with a QR code on the packaging ([egyptforum.gov.eg](https://egyptforum.gov.eg/proposals/11927)). Egyptian guidance for people selling home food tells them to phone NFSA and ask what applies to them, because it varies by product and volume ([Qumra](https://qumra.cloud/blog/%D8%A8%D9%8A%D8%B9-%D8%A7%D9%83%D9%84-%D8%A8%D9%8A%D8%AA%D9%8A-%D8%A7%D9%88%D9%86%D9%84%D8%A7%D9%8A%D9%86)), and Egyptian press describes home kitchens selling through social media away from the eyes of oversight ([Twasul](https://twaslnews5.twaslnews.com/8856208/)).

**Enforcement just changed hands, and it is still moving.** From 1 January 2026 NFSA took over inspection of the domestic food market from the Ministry of Health ([Amwal Al Ghad](https://en.amwalalghad.com/egypts-nfsa-now-oversees-local-food-market-starting-1-january/), [Ahram](https://gate.ahram.org.eg/News/5343652.aspx)). In June 2026 the Health Ministry moved to take inspection back, and NFSA replied that the power is exclusively its own ([Masrawy](https://www.masrawy.com/news/news_egypt/details/2026/6/10/3000799/)), with a transition that keeps Health Ministry food inspectors working under NFSA until July 2027 ([Ahram](https://gate.ahram.org.eg/News/5678278.aspx)). So the inspector who might walk into a home kitchen is now a food inspector with a new employer and an unsettled chain of command.

**What the Gulf does, since it is the only place with real answers.** Saudi Arabia licenses the household: a productive-family licence from the municipality, issued online, renewable for three years, and the food and drug authority says home food is licensed by the municipalities rather than by it ([my.gov.sa](https://my.gov.sa/ar/services/508930), [SFDA](https://www.sfda.gov.sa/ar/faq/%D9%87%D9%84-%D8%A7%D9%84%D9%85%D8%B9%D8%A7%D9%85%D9%84-%D8%A7%D9%84%D8%AE%D8%A7%D8%B5%D8%A9-%D8%A8%D8%A7%D9%84%D8%A3%D8%BA%D8%B0%D9%8A%D8%A9-%D9%88%D8%A7%D9%84%D9%85%D9%86%D8%AA%D8%AC%D8%A7%D8%AA-%D8%A7%D9%84%D9%85%D8%B5%D9%86%D8%B9%D8%A9-%D9%85%D9%86%D8%B2%D9%84%D9%8A%D8%A7%D9%8B-%D9%8A%D9%85%D9%83%D9%86-%D8%AA%D8%B3%D8%AC%D9%8A%D9%84%D9%87%D8%A7-%D9%81%D9%8A-%D8%A7%D9%84%D9%87%D9%8A%D8%A6%D8%A9-%D8%9F)). Saudi home-food apps sell exactly that: Nafas says "approved home cooks" in Riyadh, Jeddah and the Eastern Province ([App Store](https://apps.apple.com/ag/app/nafas-home-cooking/id6843284585)), and Meraki says "order from licensed home kitchens" ([merakiapp.sa](https://merakiapp.sa/)). The UAE licenses the person: Al Ghad in Ras Al Khaimah, Intelaq in Dubai, each tied to nationality, with a kitchen and food-safety conditions attached ([KLU on Al Ghad](https://klu.ae/blog/al-ghad-licence-ras-al-khaimah), [DIAC](https://www.diac.ae/blog/homemade-food-license-uae/)).

**And here is the fact that matters most for you.** The big delivery apps will not take a home kitchen. talabat's only home-cook route I could find was a 2021 agreement with the Ras Al Khaimah government that let holders of the emirate's Al Ghad licence sell home-cooked meals on the app ([Gulf News](https://gulfnews.com/business/retail/ras-al-khaimah-serves-up-home-cooked-meals-on-delivery-portal-talabat-via-new-deal-1.1623307380870), [Dubai media office on the DED Trader version](https://www.mediaoffice.ae/en/news/2020/november/01-11/news-dubai-economy-and-talabat-join-hands-to-support-emirati-ded-trader-license-holders-in-dubai)). That is a government licence plus a government agreement. A licence consultant puts the general rule plainly: the aggregators require a food establishment licence tied to a commercial address, and a home kitchen address is not accepted for partner onboarding ([Make My Restaurant](https://makemyrestaurant.com/home-based-food-business-uae/)).

**What you have.** Nothing on this at all. No field on a vendor for a licence, a permit or a checklist; no terms that say what a mom is responsible for; nothing in the app that tells a customer what has been checked. Your plan handles her privacy and leaves the paperwork open (`docs/plan-mart-and-home-kitchen-v1.md`, section 4).

**What it costs you.** You are the operator of record. If an inspector or a family with a sick child comes looking, the exposure lands on the business with the name on it, and the woman cooking has none of the protection a licensed operator would give her. This is not code, it is a decision you have to make before you onboard: what she signs, what you check before she goes live, what you say to a customer about her, and what you do the first time someone complains. A lawyer's hour is cheaper than the alternative, and this document cannot give you the answer.

**Before or after launch.** Before the first mom, as a policy. It does not need a build, it needs a page and a checklist.

### 7. A home cook cannot cook on demand

**What they do.** talabat sells a delivery time you pick, and says so in its own listing ("Like planning ahead? Pick what time you want us to deliver") ([App Store, Egypt](https://apps.apple.com/eg/app/talabat-food-grocery-more/id451001072)). Breadfast sells immediate or next-day ([Breadfast FAQ](https://breadfast.com/frequently-asked-questions/)). Gulf home-cook apps go further because the cooking is done by a person at home: Jood schedules a meal daily or weekly with the cook ([jood.app](https://jood.app/)), and Meraki has customers collect at the kitchen ([merakiapp.sa](https://merakiapp.sa/)).

**What you have.** Only "now". Checkout offers ASAP only, `place_order` writes `release_at = now()`, and the four `scheduled_*` settings are seeded with no reader (`docs/open-items.md`, item 1, with the lines; `supabase/migrations/0010_settings.sql:71-74`).

I am keeping this one in although it is an ordering feature, because a home kitchen is the case where it stops being a convenience and becomes the difference between a category that works and one that does not. A mom with a pot of mahshi needs the order before she starts cooking, not after. If you launch without it, every home-kitchen order is a phone call, which is exactly what your app was built to replace.

**What it costs you.** Two things: moms who cannot plan, and customers who order at 2pm and get a message saying "not today". Either the mom pre-cooks and holds food, which is a food-safety problem and a quality problem, or she refuses, and a refusal is a bad experience for the customer and a wasted pot for her.

**Before or after launch.** Before moms go live, or launch with the honest version: moms publish the dish and the hour they can deliver today, and the customer orders against that hour. That needs a field and a label, not a scheduler.

## Two one-line rules to add before the first mom

- **One mom per order.** Your plan wants it (`docs/plan-mart-and-home-kitchen-v1.md`, step 5) and it is not enforced: the cart holds three vendors today (`supabase/migrations/0160_multi_vendor_cart_on.sql`). Two moms in one basket means one rider at two homes with two different cooking times.
- **No pickup for a home kitchen.** Pickup exists (`supabase/migrations/0045_pickup.sql`), and a pickup order hands the customer a collection address, which is the one thing her page exists not to show. Your plan recommends delivery only; make it a rule in the code, not a habit.

## What to ignore, and why

- **A range of 6,000 to 8,000 products.** That is a warehouse with forecasting. A one-town Mart should hold the 300 to 600 lines people ask for twice a week, and add when a customer asks twice.
- **Dark stores and a 15-minute promise.** Rabbit's speed comes from micro-stores placed near customers ([rabbitmart.com](https://www.rabbitmart.com/how-it-works/)). You have one town and your own shop; the promise that fits is "today, when you need it", not a stopwatch.
- **A subscription.** talabat pro is EGP 79 a month and pays for itself on delivery fees across a huge order book ([talabat corporate](https://corporate.talabat.com/news/corporate-website-news-item-6/)). With a few hundred customers a subscription is a discount with extra steps.
- **Own-brand and white-label lines.** talabat names fresh imports and white labels as its next margin lever ([CMD 2024 transcript](https://stockanalysis.com/quote/dfm/TALABAT/transcripts/532956-cmd-2024/)). That needs volume to negotiate. Buy well first.
- **Ad tech for vendors.** Same transcript, same reason: it needs thousands of partners before a pound of ad spend means anything.
- **A wallet.** Every grocery study above resolves a missing item by crediting a wallet. You are cash only by rule, so solve the missing item with a cancelled line and a recalculated bill, not with credit.
- **A picker-and-pack app.** InstaShop's picker model is the worst performer in the Cairo study on stock, cold chain and produce, at 18% missing items and 72% cold chain ([The Consultants MEA](https://theconsultantsmea.com/insights/online-grocery-delivery-greater-cairo-2026)). Your own stock, in your own hands, is the better model. Do not add a middleman.

## Where you are ahead

- **Nobody with a real app serves your town.** talabat's own Egypt city list does not include Arish or any North Sinai city ([talabat Egypt sitemap](https://www.talabat.com/ar/egypt/sitemap)), and its management said in 2024 that Egypt still has "large cities of 100,000, 200,000 people in which talabat doesn't operate yet" ([CMD 2024 transcript](https://stockanalysis.com/quote/dfm/TALABAT/transcripts/532956-cmd-2024/)). Breadfast is Cairo, Giza, Alexandria and Mansoura ([Breadfast FAQ](https://breadfast.com/frequently-asked-questions/)) and Rabbit is Greater Cairo and Giza ([Rabbit FAQ](https://www.rabbitmart.com/faq/)). What you actually compete with is local: TayarX and Driver Sina, ride apps that also deliver food and parcels ([tayarx.vip](https://tayarx.vip/), [tawseela-sina.com](https://www.tawseela-sina.com/)), and Fiedk, an Arish errand app with 327 reviews on Play ([Play](https://play.google.com/store/apps/details?hl=ar&id=com.tregix.fiedk)). None of them holds its own grocery stock and none of them sells home cooking.
- **A mom gets a real checkout, not a chat.** Tablya, Lammma and most of the Gulf apps connect the customer to the cook to agree the order ([Stringers](https://stringers.io/en/apps/ios_6794864990.html), [Lammma](https://apps.apple.com/us/app/lammma-homemade-food-cairo/id6839328160)). Yours is an ordinary vendor with a cart, server-side totals, an idempotency key (`supabase/migrations/0108_checkout_idempotency_key.sql`) and a push per status change (`supabase/migrations/0047_push_notifications.sql`). That is a stronger product than the category standard.
- **You already have the money trail the specialists borrow from someone else.** Akla Bety used a third-party courier at up to EGP 50 a trip ([Al Borsa](https://alborsaanews.com/2016/07/13/865914)); Homakl promises weekly payouts ([homakl.com](https://homakl.com/)). You have your own riders, a cash ledger and a settlement screen (`supabase/migrations/0008_ledger.sql`, `0059_admin_riders_and_settlements.sql`), so a mom's money is a ledger entry rather than a promise.
- **Her menu costs you a photo, not a data-entry session.** A vendor can photograph a printed menu and get items and prices proposed for approval (`workers/menu-ai`, `supabase/migrations/0117_menu_ai_usage.sql`). In a category where supply is fifty women with handwriting, that is the difference between onboarding ten moms a week and onboarding two.
- **The privacy rule can sit in the database.** Your plan puts the mom rule on the table and the function rather than on a screen, so a screen written next month cannot leak her (`docs/plan-mart-and-home-kitchen-v1.md`, step 1). None of the apps I read claims that.

## What I could not verify

- **Whether any Egyptian home-food app holds a licence, or claims one.** None of the five I read says it does, and none says it does not. I also found no case of NFSA acting against a home kitchen, so I cannot tell you what enforcement looks like in practice.
- **Whether talabat has home cooks in Egypt.** I found the Ras Al Khaimah agreement and nothing for Egypt. Its Play listing warns that features vary by country, so I will not claim either way ([Play](https://play.google.com/store/apps/details?hl=en&id=com.talabat)).
- **How talabat stops its own Mart from undercutting the shops on its app.** I found no published policy. What the sources show is price positioning rather than policy: talabat mart averaged 9.1% above the cheapest Cairo store and was cheapest on 29% of shared items ([The Angry Shopper](https://theangryshopper.com/stores/talabat)), and an Egyptian trade piece named it the most expensive of the apps it compared ([Food Today, 2023](https://www.foodtodayeg.com/Section-164/%D8%B3%D9%84%D8%A7%D8%B3%D9%84-%D8%AA%D8%AC%D8%A7%D8%B1%D9%8A%D8%A9/%D8%AA%D9%81%D8%A7%D9%88%D8%AA-%D9%83%D8%A8%D9%8A%D8%B1-%D8%A8%D9%8A%D9%86-%D8%A3%D8%B3%D8%B9%D8%A7%D8%B1-%D8%A7%D9%84%D8%B3%D9%84%D8%B9-%D8%B9%D9%84%D9%89-%D8%A7%D9%84%D8%A3%D8%A8%D9%84%D9%83%D9%8A%D8%B4%D9%8A%D9%86-%D9%84%D9%8A%D9%87-%D8%B7%D9%84%D8%A8%D8%A7%D8%AA-%D9%85%D8%A7%D8%B1%D8%AA-%D8%A7%D9%84%D8%A3%D9%83%D8%AB%D8%B1-%D8%A7%D8%B1%D8%AA%D9%81%D8%A7%D8%B9%D8%A7-24178)). That reads like a deliberate "convenience, not cheapest" position, but it is my reading, not their statement.
- **Breadfast's current product count and pricing.** The 6,000 to 7,000 figure per fulfilment centre is Sacra's, not Breadfast's, and I could not confirm it from the company ([Sacra](https://sacra.com/c/breadfast/)).
- **Whether your Mart would need an NFSA food handling licence at all,** and whether a home kitchen could ever be registered. That is a lawyer's answer, and it may differ by governorate.
- **How any of these platforms handles a bad-meal claim or insurance,** which is the question that follows from the licensing gap and which none of the sources discusses.
- **The state of your own plan.** `docs/plan-mart-and-home-kitchen-v1.md` says plainly that nothing in it is built, and I found nothing in the repo that contradicts that. So every "you have" in the Mart section describes what the platform does today for ordinary shops, not a Mart.

## Sources, in one place

- The Cairo grocery study, 500 orders, ten platforms: https://theconsultantsmea.com/insights/online-grocery-delivery-greater-cairo-2026
- talabat Mart, own stores and the two-model structure: https://stockanalysis.com/quote/dfm/TALABAT/transcripts/532956-cmd-2024/
- talabat Mart prices against Cairo stores: https://theangryshopper.com/stores/talabat
- talabat mart launched in Egypt, 30 minutes, dark stores: https://egyptian-gazette.com/technology/talabat-launches-30-minute-grocery-delivery-service-in-egypt/
- talabat pro, EGP 79 a month, grocery minimums: https://corporate.talabat.com/news/corporate-website-news-item-6/
- talabat Egypt city list: https://www.talabat.com/ar/egypt/sitemap
- talabat app listing, Egypt: https://apps.apple.com/eg/app/talabat-food-grocery-more/id451001072 and https://play.google.com/store/apps/details?hl=en&id=com.talabat
- Breadfast: https://breadfast.com/frequently-asked-questions/ and https://breadfast.com/
- Breadfast model and store count: https://sacra.com/c/breadfast/
- Rabbit: https://www.rabbitmart.com/ , https://www.rabbitmart.com/how-it-works/ , https://www.rabbitmart.com/faq/
- InstaShop: https://play.google.com/store/apps/details?hl=en&id=com.stedor.instashop
- Tablya: https://play.google.com/store/apps/details?id=com.tablya.app , https://stringers.io/en/apps/ios_6794864990.html
- Akla Bety: https://www.aklabety.com/ , https://alborsaanews.com/2016/07/13/865914
- Homakl: https://homakl.com/
- Lammma: https://apps.apple.com/us/app/lammma-homemade-food-cairo/id6839328160
- Tabbakha: https://apps.apple.com/eg/app/tabbakha/id6832283533
- Jood: https://jood.app/
- Nafas: https://apps.apple.com/ag/app/nafas-home-cooking/id6843284585
- Meraki: https://merakiapp.sa/
- Neema: https://neema-sa.com/
- Toque: https://www.toque.app/
- talabat home cooks in Ras Al Khaimah: https://gulfnews.com/business/retail/ras-al-khaimah-serves-up-home-cooked-meals-on-delivery-portal-talabat-via-new-deal-1.1623307380870
- Home-food licensing in the UAE: https://klu.ae/blog/al-ghad-licence-ras-al-khaimah , https://www.diac.ae/blog/homemade-food-license-uae/ , https://makemyrestaurant.com/home-based-food-business-uae/
- Saudi productive-family licence: https://my.gov.sa/ar/services/508930 , https://www.sfda.gov.sa/ar/faq/%D9%87%D9%84-%D8%A7%D9%84%D9%85%D8%B9%D8%A7%D9%85%D9%84-%D8%A7%D9%84%D8%AE%D8%A7%D8%B5%D8%A9-%D8%A8%D8%A7%D9%84%D8%A3%D8%BA%D8%B0%D9%8A%D8%A9-%D9%88%D8%A7%D9%84%D9%85%D9%86%D8%AA%D8%AC%D8%A7%D8%AA-%D8%A7%D9%84%D9%85%D8%B5%D9%86%D8%B9%D8%A9-%D9%85%D9%86%D8%B2%D9%84%D9%8A%D8%A7%D9%8B-%D9%8A%D9%85%D9%83%D9%86-%D8%AA%D8%B3%D8%AC%D9%8A%D9%84%D9%87%D8%A7-%D9%81%D9%8A-%D8%A7%D9%84%D9%87%D9%8A%D8%A6%D8%A9-%D8%9F
- Egypt's food safety rules: https://nfsa.gov.eg/Images/App_PP/DeskTop/App_Web/1/MyWebMedia/PDF1/%D9%82%D8%B1%D8%A7%D8%B1%20%D9%85%D8%AC%D9%84%D8%B3%20%D8%A7%D9%84%D8%A5%D8%AF%D8%A7%D8%B1%D8%A9%20%D8%B1%D9%82%D9%85%2011%20%D9%84%D8%B3%D9%86%D8%A9%202020%20%D8%A7%D8%B4%D8%AA%D8%B1%D8%A7%D8%B7%D8%A7%D8%AA%20%D8%B3%D9%84%D8%A7%D9%85%D8%A9%20%D8%A7%D9%84%D8%BA%D8%B0%D8%A7%D8%A1%20%D9%81%D9%8A%20%D8%A7%D9%84%D9%85%D9%86%D8%B4%D8%A2%D8%AA%20%D8%A7%D9%84%D8%BA%D8%B0%D8%A7%D8%A6%D9%8A%D8%A9.pdf
- NFSA takes over domestic inspection: https://en.amwalalghad.com/egypts-nfsa-now-oversees-local-food-market-starting-1-january/ , https://gate.ahram.org.eg/News/5343652.aspx , https://www.masrawy.com/news/news_egypt/details/2026/6/10/3000799/ , https://gate.ahram.org.eg/News/5678278.aspx
- The home-kitchen certificate proposal: https://egyptforum.gov.eg/proposals/11927
- Home food sold outside oversight in Egypt: https://twaslnews5.twaslnews.com/8856208/
- Guidance for Egyptians selling home food: https://qumra.cloud/blog/%D8%A8%D9%8A%D8%B9-%D8%A7%D9%83%D9%84-%D8%A8%D9%8A%D8%AA%D9%8A-%D8%A7%D9%88%D9%86%D9%84%D8%A7%D9%8A%D9%86
- Local apps in Arish: https://tayarx.vip/ , https://www.tawseela-sina.com/ , https://play.google.com/store/apps/details?hl=ar&id=com.tregix.fiedk
