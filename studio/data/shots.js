// The set, as data: order, screen, and the caption in each language.
// Caption rules (docs/app-store/screenshots.md): a sentence a person would
// read, carrying the words someone actually searches; no pricing words.
window.STUDIO_SHOTS = [
  { id: '01-home', screen: '01-home', order: 1,
    en: 'Restaurants and groceries\nin El Arish,\ndelivered to your door.',
    ar: 'مطاعم وبقالة العريش\nتوصيل لحد باب البيت' },
  { id: '02-search', screen: '02-search', order: 2,
    en: 'Search by shop,\nor by the dish itself.',
    ar: 'ابحث باسم المحل\nأو باسم الأكلة' },
  { id: '03-menu', screen: '03-menu', order: 3,
    en: 'Sizes, options and photos\non every item.',
    ar: 'أحجام واختيارات\nوصور على كل صنف' },
  { id: '04-basket', screen: '04-basket', order: 4,
    en: 'One basket, one address,\none delivery.',
    ar: 'سلة واحدة وعنوان واحد\nوتوصيل واحد' },
  // Not in the iPad set: that page is one viewport tall there, so the promo
  // card's top edge sits inside the frame and no scroll offset moves it out
  // (docs/app-store/screenshots.md). The doc's iPad list has no checkout shot.
  { id: '05-checkout', screen: '05-checkout', order: 5, omit: ['ipad'],
    en: 'To your door,\nor collect it yourself.',
    ar: 'توصيل للبيت\nأو استلام من الفرع' },
  { id: '06-tracking', screen: '06-tracking', order: 6,
    en: 'Two shops, one order,\nevery step tracked.',
    ar: 'طلب واحد من محلين\nوتابع كل خطوة' },
  { id: '07-orders', screen: '07-orders', order: 7,
    en: 'Every order, past\nand on its way.',
    ar: 'كل طلباتك، اللي فات\nواللي في الطريق' },
  { id: '08-profile', screen: '08-profile', order: 8,
    en: 'Arabic and English,\nright to left.',
    ar: 'بالعربي والإنجليزي\nمن اليمين للشمال' },
];
