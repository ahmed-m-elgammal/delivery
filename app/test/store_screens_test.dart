// The app screens that the store studio composes into listing images.
//
//   cd app && flutter test test/store_screens_test.dart
//
// Writes PNGs to ../studio/screens/<device>/<lang>/<id>.png. Not a gate.
// The studio (studio/index.html) does the composing, the caption and the
// export; this file only produces the real screens, at each store device's
// exact pixel size, through the same widget tree the app ships.
//
//   phone   430 x 932  at 3x = 1290 x 2796   iPhone large Dynamic Island
//   tablet  1032 x 1376 at 2x = 2064 x 2752  iPad 13-inch
//   android 360 x 640  at 3x = 1080 x 1920   Play phone, 9:16
//
// A new device size needs its screens rendered here: the app's layout depends
// on the width, so scaling one device's screen into another's frame would show
// a layout that device never shows.
//
// Copy rules for the frames live in docs/app-store/screenshots.md: no pricing
// words in frame, so Home is rendered with no active promos and the cart is
// shot above the promo field and the free-cancel note.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:help/help.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/features/profile/last_order_date.dart';
import 'package:mobile/features/profile/profile_wiring.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';
import 'package:settings/settings.dart';
import 'package:settings/settings_testing.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

class Device {
  const Device(this.w, this.h, this.ratio, this.folder);
  final double w;
  final double h;
  final double ratio;
  final String folder;
}

const phone = Device(430, 932, 3, 'phone');
const tablet = Device(1032, 1376, 2, 'tablet');
const android = Device(360, 640, 3, 'android');

/// The dashboard's support number, so the cart and tracking screens draw the
/// Call and WhatsApp controls a configured build draws.
const _supportNumber = '+201025846123';

/// The fixture home with no active promos. The carousel is dropped when the
/// list is empty, so this is a state the app reaches, and it keeps the
/// "20% off delivery" and "Free delivery" cards out of the frame (2.3.7).
class _NoPromoRepository implements CatalogRepository {
  const _NoPromoRepository(this.inner);
  final CatalogRepository inner;

  @override
  Future<HomeData> fetchHome() async {
    final d = await inner.fetchHome();
    return HomeData(
      addressEn: d.addressEn,
      addressAr: d.addressAr,
      cartItemCount: d.cartItemCount,
      activeOrder: d.activeOrder,
      lastOrder: d.lastOrder,
      promos: const [],
      vendors: d.vendors,
    );
  }

  @override
  Future<VendorPageData> fetchVendor(String vendorId) =>
      inner.fetchVendor(vendorId);
}

/// The dashboard's support number on the tracking detail.
class _SupportTracking extends InMemoryOrdersRepository {
  _SupportTracking({super.now});

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async {
    final d = await super.fetchActiveOrderTracking();
    if (d == null) return null;
    return OrderTrackingDetail(
      displayId: d.displayId,
      vendorCount: d.vendorCount,
      itemCount: d.itemCount,
      totalPiasters: d.totalPiasters,
      etaEn: d.etaEn,
      etaAr: d.etaAr,
      parts: d.parts,
      cancelWindowMin: d.cancelWindowMin,
      helpWhatsappNumber: _supportNumber,
    );
  }
}

typedef ScreenBuilder = Widget Function(Locale locale);
typedef Interactor = Future<void> Function(WidgetTester tester, Locale locale);

void main() {
  setUpAll(() async {
    await loadBrandFonts();
    // stills: entrances and pulses are captured at rest
    AppMotion.turnOffForTests();
  });
  tearDownAll(AppMotion.turnOnForTests);

  Future<void> capture(
    WidgetTester tester,
    Device device,
    Locale locale,
    ScreenBuilder screen,
    String id, {
    Interactor? interact,
  }) async {
    final key = GlobalKey();
    tester.view.physicalSize = Size(device.w, device.h);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: SizedBox(
            width: device.w,
            height: device.h,
            child: screen(locale),
          ),
        ),
      );
      await precacheImage(
        const AssetImage('assets/brand/marketak_icon.png', package: 'shared_ui'),
        tester.element(find.byType(Navigator).first),
      );
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();
    });

    if (interact != null) await interact(tester, locale);
    await tester.pump();

    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    late Uint8List png;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: device.ratio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      png = data!.buffer.asUint8List();
      image.dispose();
    });
    final out = File(
      '../studio/screens/${device.folder}/${locale.languageCode}/$id.png',
    );
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(png);
    // let any debounce the screen armed fire before the test tears down
    await tester.pump(const Duration(seconds: 2));
  }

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
      onOrderAgain: (_) {},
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
        cartRepository: InMemoryCartRepository.fixture(),
        promoRepository: const FakePromoRepository(),
        ordersRepository: InMemoryOrdersRepository(),
      )..setFulfilment(pickup ? Fulfilment.pickup : Fulfilment.delivery),
      cartRepository: InMemoryCartRepository.fixture(),
      promoRepository: const FakePromoRepository(),
      ordersRepository: InMemoryOrdersRepository(),
      support: (contacts: const SupportContacts(_supportNumber), open: (_) {}),
      addressLine: locale.languageCode == 'ar'
          ? 'شارع السلام، عمارة 12، الدور 3'
          : 'El Salam St, building 12, floor 3',
      etaLine: locale.languageCode == 'ar'
          ? 'العريش · 8 دقايق'
          : 'Al Arish · 8 min away',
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
      onOrderAgain: (_) {},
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

  final screens = <({String id, ScreenBuilder build, Interactor? act})>[
    (id: '01-home', build: homeScreen, act: null),
    (
      id: '02-search',
      build: searchScreen,
      act: (t, locale) async {
        await t.enterText(
          find.byType(TextField),
          locale.languageCode == 'ar' ? 'فراخ' : 'chicken',
        );
        await t.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 2)),
        );
        // elapse the debounce and the fixture's own round trip, then settle
        await t.pump();
        await t.pump(const Duration(seconds: 1));
        await t.pump(const Duration(seconds: 1));
        await t.pump();
      },
    ),
    (id: '03-menu', build: vendorScreen, act: null),
    (id: '04-basket', build: (l) => cartScreen(l, pickup: false), act: null),
    (id: '05-checkout', build: (l) => cartScreen(l, pickup: true), act: null),
    (id: '06-tracking', build: trackingScreen, act: null),
    (
      id: '07-orders',
      build: ordersScreen,
      act: (t, locale) async {
        await t.tap(
          find.text(locale.languageCode == 'ar' ? 'الطلبات' : 'Orders'),
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        await t.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 1)),
        );
        await t.pump();
        await t.pump();
      },
    ),
    (
      id: '08-profile',
      build: profileScreen,
      act: (t, locale) async {
        await t.tap(find.byIcon(Icons.person_outline));
        await t.pumpAndSettle();
      },
    ),
  ];

  const devices = [phone, tablet, android];
  const locales = [Locale('en'), Locale('ar')];

  for (final device in devices) {
    for (final locale in locales) {
      for (final s in screens) {
        testWidgets('${s.id} ${locale.languageCode} ${device.folder}', (
          tester,
        ) async {
          await capture(
            tester,
            device,
            locale,
            s.build,
            s.id,
            interact: s.act,
          );
        });
      }
    }
  }
}
