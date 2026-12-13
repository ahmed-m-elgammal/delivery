# Screenshot plan

## What App Store Connect requires

Read from Apple's screenshot specifications on 14 December 2026
(<https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/>):

- At least one screenshot, up to **10 per device size**, per localization, in
  `.png`, `.jpg` or `.jpeg`. No alpha channel, no transparency.
- **Required for this app:** at least one screenshot for **iPhone with Dynamic
  Island (medium display)** and, because the app runs on iPad, at least one for
  the **iPad 13-inch** display. Apple's own words: "iPhone: At least one
  screenshot for iPhone with Dynamic Island (medium display). iPad (if your app
  supports iPadOS): At least one screenshot for iPad 13-inch display."
- If the interface is consistent across sizes, one set at the highest resolution
  is enough and App Store Connect scales it down: "you only need to provide
  screenshots for the highest required resolution."

This app is universal (`TARGETED_DEVICE_FAMILY = "1,2"`) and ships Arabic and
English, so the store needs **four sets**: iPhone English, iPhone Arabic, iPad
English, iPad Arabic.

| Set | Capture at | Notes |
| --- | --- | --- |
| iPhone, large with Dynamic Island | **1320 × 2868** (iPhone 17 Pro Max / 16 Pro Max) | Upload this one and let App Store Connect scale down to the 6.1" and 6.5" sizes. It is the highest resolution Apple lists for iPhone today. |
| iPhone, medium with Dynamic Island | 1206 × 2622 (iPhone 17 / 16 Pro) or 1179 × 2556 | Apple names the medium display as the required one. If App Store Connect's drop zone insists on it, capture this set on a 6.1" device rather than downscaling: the layout is the one a reviewer will see on a 6.1" phone. |
| iPad 13-inch | **2064 × 2752** (iPad Pro M5/M4, iPad Air M4/M3/M2) | Required. 2048 × 2732 is also accepted for the 13" slot. |
| iPhone Duo | 1398 × 2034 / 2007 × 2853 | **Not needed.** Apple says these become required from April 2027 for apps built with the iOS 27.1 SDK or later. |

App Store Connect's own drop zones are the final word on the day: they accept or
refuse a size outright, and they are the only authority worth trusting over a
page that changes yearly.

## Before a single shot is taken

1. **Use real content.** The store build has no fixtures (fixtures are demo-build
   only), so every screenshot shows live shops and real items from El Arish. Pick
   one restaurant and one market with good photography and a full menu, and use
   them for the whole set so the listing looks like one city, not a collage.
2. **An order has to exist to shoot tracking.** That means placing one real order
   on a review device, or using an order from a real customer with their name and
   address out of frame. The tracking shot is worth that trouble; it is the screen
   that explains the app best.
3. **Shoot on the real device sizes above**, not on a simulator, so the status bar
   and the safe areas are real. Arabic shots come from a phone set to Arabic, not
   from a mirrored image of the English ones: the Arabic build has its own fonts,
   its own digits and its own layout, and a mirrored English shot is obvious to an
   Arabic speaker.
4. **Every shot shows the app in use** (2.3.3). No splash screen, no login screen,
   no title art.
5. **Ali approves the set before upload**, the same way screen PRs are approved
   (`AGENTS.md`).

## The one rule that outranks the rest

**No pricing words in overlay copy, and the "Free cancel" line must not be in
frame.** Guideline 2.3.7 forbids prices and pricing claims in metadata, and the
audit flags two places where the app's own copy would leak into a shot:

| String | Where it lives | What to do |
| --- | --- | --- |
| `Free cancel for 5 minutes, or until the vendor accepts.` (`freeCancelNote`, `packages/cart/lib/l10n/cart_en.arb:59`) | Cart, directly above the Place order button | Shoot the cart scrolled to the **top**: items, shop names and the address are in frame, the cancel note is below the fold. Check the finished PNG for the string before uploading. |
| `كود الخصم` ("discount code", `cart_ar.arb:11`) | Cart, promo field | Same treatment: the promo field stays out of frame in both languages. |
| The offer popup shown at launch | Home | Wait for it to close, or open the app with it already seen, before shooting home. |

Everything else that shows a number — an item's price, the delivery fee on a shop
card — is the shop's own content and is what a delivery app looks like. It stays.
If App Review ever objects to the delivery fee line on a card, that is a
conversation about 2.3.7, not a reason to fake the screen.

**The check before upload:** text inside an image cannot be grepped, so a person
reads each finished screenshot against this list, in both languages:

`free`, `Free`, `free cancel`, `discount`, `offer`, `deal`, `save`, `%`,
`مجان`, `مجاناً`, `خصم`, `كود الخصم`, `عرض`, `تخفيض`, `أرخص`, any amount of money
written as a claim about the app.

## The shot list

Eight for iPhone, six for iPad. Overlay text sits in a band above or below the
device screen; it is short enough to read at thumbnail size.

| # | Screen | What has to be visible | Overlay (English) | Overlay (Arabic) |
| --- | --- | --- | --- | --- |
| 1 | Home, vendor list | Address line at the top, search bar, three or four shops with photos, prep time and open/closed pills | **The shops of El Arish, in one app** | **محلات العريش في تطبيق واحد** |
| 2 | Search results | The search field with a product typed in, results from more than one shop | **Search by shop or by product** | **ابحث باسم المحل أو الصنف** |
| 3 | Shop page, menu | Category chips, items with photos, one item with a size or option choice open | **Sizes and options before you add it** | **الأحجام والاختيارات قبل ما تضيف** |
| 4 | Cart, scrolled to the top | Two shops' items, the address card, the total; **the cancel note and the promo field out of frame** | **One basket, from more than one shop** | **سلة واحدة من أكثر من محل** |
| 5 | Checkout address and fulfilment | The saved address with floor and landmark, and the delivery / pickup choice | **To your door, or collect it yourself** | **توصيل للبيت أو استلام بنفسك** |
| 6 | Order tracking | The seven steps with the current one marked, and the Help button | **Every step is a notification** | **كل خطوة بتوصلك إشعار** |
| 7 | Orders list | Two past orders with their dates, and Order again | **Order again in a couple of taps** | **اطلب تاني بضغطة** |
| 8 | Profile | Saved addresses, the language row, the notification switch | **Arabic and English, your way** | **بالعربي والإنجليزي، زي ما تحب** |

iPad set, in this order: home (1), shop menu (3), cart (4), tracking (6), orders
(7), profile (8). The iPad layout is the same screen at a wider size, so the
overlay copy is the same; do not reuse the iPhone PNGs, Apple requires the iPad
size and will show the difference.

Shot 5 is the one that shows cash payment without saying anything about money:
the payment row reads "Cash on delivery", which is a fact about the app, not a
price.

## Where the sets go

| App Store Connect field | Value |
| --- | --- |
| App Store → Screenshots → iPhone 6.9" (or the largest slot offered) | the eight English shots, then the same eight in Arabic under the Arabic localization |
| App Store → Screenshots → iPad 13" | the six English shots, then the six in Arabic |
| App Preview | none. A preview is optional, and a bad one is worse than none. |

File names, so the next person can tell them apart:
`shot-01-home-en-iphone.png`, `shot-01-home-ar-iphone.png`, `shot-01-home-en-ipad.png`.
No spaces, no Arabic file names: the upload form mangles them.

## After the first submission

The first three shots are the ones people actually see in search results. Once
there is real usage, re-shoot shot 1 with the shops customers open most, and keep
the overlay copy identical between versions so the listing reads as one product.
