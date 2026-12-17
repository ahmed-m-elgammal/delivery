part of 'store_screens_test.dart';

// ------------------------------------------------------------- screens

Widget homeScreen(Locale locale) => MaterialApp(
  locale: locale,
  debugShowCheckedModeBanner: false,
  theme: brandTestTheme(),
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: HomeScreen(
    repository: const _NoPromoRepository(FakeCatalogRepository()),
    ordersRepository: InMemoryOrdersRepository(),
    cartRepository: InMemoryCartRepository.fixture(),
    onTrackOrder: () {},
    onViewCart: () {},
    onOrderAgain: (_, _) {},
  ),
);

Widget searchScreen(Locale locale) => MaterialApp(
  locale: locale,
  debugShowCheckedModeBanner: false,
  theme: brandTestTheme(),
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: SearchScreen(
    repository: const FakeDishSearchRepository(),
    onOpenVendor: (_) {},
  ),
);

Widget vendorScreen(Locale locale) => MaterialApp(
  locale: locale,
  debugShowCheckedModeBanner: false,
  theme: brandTestTheme(),
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: VendorScreen(
    vendorId: 'abu-tarek',
    repository: const FakeCatalogRepository(),
    cartRepository: InMemoryCartRepository.fixture(),
    onCall: (_) {},
    onWhatsApp: (_) {},
  ),
);

/// A basket with every product the fixture carries. The cart is shot at the
/// top, and a two-item basket is short enough that the promo field comes into
/// frame; a real family order is taller than the screen, so the field sits
/// below the fold where docs/app-store/screenshots.md requires it to be.
InMemoryCartRepository _fullBasket() => InMemoryCartRepository(
seed: [
  CartVendorPart(
    vendor: FakeCatalogRepository.fixtureVendor,
    lines: [
      for (final id in const [
        'chicken-shawarma',
        'falafel',
        'mixed-grill',
        'kofta',
        'grilled-chicken',
        'tahini-salad',
        'pepsi',
      ])
        CartLine(
          product: FakeCatalogRepository.fixtureProduct(id),
          quantity: 1,
        ),
    ],
  ),
],
);

Widget cartScreen(Locale locale, {required bool pickup}) => MaterialApp(
  locale: locale,
  debugShowCheckedModeBanner: false,
  theme: brandTestTheme(),
  localizationsDelegates: const [
    ...CartLocalizations.localizationsDelegates,
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CartLocalizations.supportedLocales,
  home: CartScreen(
    viewModel: CartViewModel(
      cartRepository: _fullBasket(),
      promoRepository: const FakePromoRepository(),
      ordersRepository: InMemoryOrdersRepository(),
    )..setFulfilment(pickup ? Fulfilment.pickup : Fulfilment.delivery),
    cartRepository: _fullBasket(),
    promoRepository: const FakePromoRepository(),
    ordersRepository: InMemoryOrdersRepository(),
    addressLine: locale.languageCode == 'ar'
        ? 'شارع السلام، عمارة 12، الدور 3'
        : 'El Salam St, building 12, floor 3',
    etaLine: locale.languageCode == 'ar'
        ? 'العريش · 8 دقايق'
        : 'Al Arish · 8 min away',
    // the app's own launcher, stubbed: without it the frame draws no Call row
    // while the shipped screen does, and these frames become listing images
    onOpenLink: (_) {},
  ),
);

Widget trackingScreen(Locale locale) => MaterialApp(
  locale: locale,
  debugShowCheckedModeBanner: false,
  theme: brandTestTheme(),
  localizationsDelegates: const [
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: OrdersLocalizations.supportedLocales,
  home: OrderTrackingScreen(
    repository: _SupportTracking(now: () => DateTime(2025, 12, 3, 20, 2)),
    viewModel: OrderTrackingViewModel(
      repository: _SupportTracking(now: () => DateTime(2025, 12, 3, 20, 2)),
      now: () => DateTime(2025, 12, 3, 20, 4),
    ),
    onOpenLink: (_) {},
  ),
);

Widget ordersScreen(Locale locale) => MaterialApp(
  locale: locale,
  debugShowCheckedModeBanner: false,
  theme: brandTestTheme(),
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: HomeScreen(
    repository: const _NoPromoRepository(FakeCatalogRepository()),
    ordersRepository: InMemoryOrdersRepository(),
    cartRepository: InMemoryCartRepository.fixture(),
    onOrderAgain: (_, _) {},
    onTrackOrder: () {},
  ),
);

Widget profileScreen(Locale locale) => MaterialApp(
  locale: locale,
  debugShowCheckedModeBanner: false,
  theme: brandTestTheme(),
  localizationsDelegates: const [
    ...SettingsLocalizations.localizationsDelegates,
    ...CatalogLocalizations.localizationsDelegates,
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: SettingsLocalizations.supportedLocales,
  home: HomeScreen(
    repository: const _NoPromoRepository(FakeCatalogRepository()),
    ordersRepository: InMemoryOrdersRepository(),
    cartRepository: InMemoryCartRepository.fixture(),
    onTrackOrder: () {},
    profileTabBuilder: (openOrders) => LastOrderDate(
      repository: InMemoryOrdersRepository(),
      builder: (lastOrder) => profileTab(
        repository: InMemorySettingsRepository(),
        openOrders: openOrders,
        lastOrder: lastOrder,
        openAddresses: () {},
        openProfileEditor: () async => false,
        openTerms: () {},
        openPrivacy: () {},
        riderSelfSignup: true,
        onSignedOut: () {},
        version: '1.0.0',
      ),
    ),
  ),
);
