# Arabic listing

App Store Connect → the version → **App Store** tab → **Arabic** localization.
The same limits apply: name 30 characters, subtitle 30, keywords 100 **bytes**
(Arabic letters are two bytes each in UTF-8, so a hundred bytes is about fifty
letters), promotional text 170, description 4000.

This localization is not a translation of the English one. It is written in the
Arabic an Egyptian customer reads, with the same facts and the same limits.

## Name (30 characters)

```
ماركتك: توصيل البقالة
```
21 characters. ماركتك is the name Ali agreed (`AGENTS.md`), and توصيل البقالة
carries the two words an Arabic search uses for this service.

## Subtitle (30 characters)

```
أكل ومحلات في العريش
```
20 characters. Adds restaurants and the city. العريش is the city in the app's own
`service_area_city` setting, written the way Egyptians write it.

## Keywords (100 bytes)

```
سوبر ماركت,دليفري,مطاعم,مشتريات,سوق,مقاضي,أوردر
```
87 bytes, which is 7 terms. Arabic spends two bytes a letter, so the field holds
about half as much as it does in English; every term here is one an Egyptian
actually types.

Left out on purpose:

- `ماركتك`, `توصيل`, `البقالة`, `العريش`, `أكل`, `محلات` — already indexed through
  the name and the subtitle.
- `طلبات` — that is Talabat's brand in Egypt, and a trademark in metadata is
  2.3.7. The generic word is أوردر.
- `مجاني`, `خصم`, `أرخص`, `عرض` — pricing words.
- `دواء` — the app sells no medicine: a pharmacy sells health products only
  (26 Dec 2026).
- `صيدلية` — the kind exists in the app, but no pharmacy is live in El Arish
  yet. The field is at 87 of 100 bytes and the word costs 13 with its comma, so
  it lands at exactly 100 and spends the last byte. Add it on the day one
  opens, and drop a term if the budget is tighter by then.

## Promotional text (170 characters)

```
التوصيل الآن في العريش: مطاعم ومحلات وسوبر ماركت في تطبيق واحد. ادفع كاش عند الباب، وتابع كل خطوة في طلبك، والتطبيق بالعربي والإنجليزي.
```
The same three facts as the English field: the city, cash at the door, both
languages.

## Description (4000 characters)

```
محلات العريش في تطبيق واحد.

ماركتك يوصّل لك مطاعم ومحلات وسوبر ماركت ومتاجر العريش. اجمع طلبك من محل واحد أو من أكثر من محل، واستلمه في بيتك أو خُذه بنفسك من الفرع، وادفع للمندوب كاش لما يوصلك. لا بطاقة ولا محفظة ولا رصيد تشحنه.

لاقي اللي أنت عايزه
- محلات المدينة في قائمة واحدة، وكل محل بيظهر مواعيد عمله ووقت التجهيز ورسوم التوصيل قبل ما تطلب.
- ابحث باسم المحل أو باسم الصنف: اكتب اللي محتاجه وشوف أنهي محل عنده.
- قوائم فيها صور وأحجام واختيارات، والأصناف اللي خلصت بيظهر عليها إنها غير متاحة.
- المحلات اللي بتوصّل بمندوبينها بيظهر عليها ذلك، فأنت عارف مين اللي جاي.

طلبك محسوب
- اجمع طلبك من محل واحد، أو من أكثر من محل في طلب واحد.
- استخدم كود البرومو في صفحة الطلب.
- اكتب ملاحظة للمحل، وملاحظة للمندوب.
- اختار التوصيل للبيت أو الاستلام من الفرع.
- رسوم التوصيل ظاهرة قبل ما تأكد، والعنوان البعيد ما بيترفضش: بتشوف الرسوم الأعلى الأول وتقرر.
- الدفع كاش عند التسليم، أو كاش في الفرع لما تستلم. مفيش أي مبلغ بيتحصل داخل التطبيق.

تابع كل خطوة
- تم الطلب، تم القبول، جاري التجهيز، جاهز، تم الاستلام من المحل، في الطريق، تم التسليم. كل خطوة بتوصلك إشعار، فمش محتاج تسيب التطبيق مفتوح.
- تقدر تلغي من شاشة الطلب لحد ما المحل يقبل، أو خلال أول خمس دقايق.
- اطلب تاني بضغطة.
- احفظ عناوينك بالدور والشقة والعلامة المميزة وملاحظة للمندوب، وحدد النقطة على الخريطة بنفسك.

بالعربي والإنجليزي
التطبيق بلغتين، من اليمين للشمال ومن الشمال لليمين، والأرقام مكتوبة بالطريقة اللي كل لغة بتكتبها.

اتفرج من غير حساب
افتح التطبيق واتفرج كضيف. وسجّل الدخول بحساب Apple أو Google لما تحب تطلب.

للمناديب
المناديب بيستخدموا نفس التطبيق. سجّل الدخول، ولما الفريق يوافق على حسابك، بيظهر لك «وضع المندوب» في حسابك ويفتح لك جانبك: الطلبات اللي مستنية مندوب، وخطوات كل توصيل، والكاش اللي بتحصّله عند الباب، وكشف حسابك وسجل توصيلاتك.

ماركتك خدمة توصيل في العريش، شمال سيناء، مصر. الدفع كاش. والدعم على بعد ضغطة من كل طلب، بمكالمة أو على واتساب.
```

One word changed on purpose: the app's own Arabic label for the promo field is
كود الخصم ("discount code", `cart_ar.arb:11`). The description says كود البرومو
instead. The field is the same field, but خصم is a pricing word and this folder
keeps pricing words out of metadata (2.3.7). The same word is why the promo field
stays out of frame in the Arabic screenshots (`screenshots.md`).

## What's New

Same as English: the field is not offered for a first version. Leave it empty.

## Support and marketing URLs

Localized only if the pages themselves are localized. An Arabic support URL that
opens an English page is worse than the English URL: leave both fields pointing at
the same page until there is an Arabic one. `<PLACEHOLDER: same as the English
listing>`.

## Notes on the Arabic ASO

- **The Arabic name is the brand alone plus the service.** ماركتك is what people
  will say; توصيل البقالة is what they will type.
- **Egyptian spelling, not classical.** العريش, كاش, عايز, بتاع are the words in
  use in North Sinai. A formal register here reads like a government page and
  ranks for nothing.
- **The two-byte problem.** Seven Arabic terms fill the keyword field. Adding an
  eighth means dropping one, so the list is ordered by what a customer types
  first, not by what looks complete.
- **No city other than El Arish is named**, here or in the English listing. When
  the service area grows, both subtitles change together.
