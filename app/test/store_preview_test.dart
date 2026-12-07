import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';
import 'package:test_harness/test_harness.dart';

/// Store-listing screenshots: the four screens Play shows, in English and
/// Arabic, at exactly 1080 x 1920 (Play's phone screenshot size), captured
/// from the real screens with the real theme and fonts.
///
/// Two rules shaped this file. The data is plainly generic on purpose
/// ("Shop A", "Item 1", no promo code, no real vendor name), because these
/// images are public and Play reviews them. And the capture is the full
/// logical width of the phone, never a crop, so nothing is clipped at the
/// sides: 432 x 768 logical points at 2.5x, the frame of a real 1080 x 1920
/// handset, so each screen is composed to end inside the image.
///
/// Gated behind a define so the normal `flutter test` run skips it, and it
/// writes PNGs rather than comparing goldens: the images are for review, not
/// a pixel gate that would differ between machines. Render them with
/// `flutter test test/store_preview_test.dart --dart-define=STORE_SHOTS=true`.
const bool _enabled = bool.fromEnvironment('STORE_SHOTS');

/// 2.5x: 432 x 768 logical points, the frame of a 1080 x 1920 phone. Play
/// takes the image at exactly 1080 x 1920, so nothing is cropped or scaled.
const double _dpr = 2.5;

const Size _phone = Size(1080, 1920);

const Locale _en = Locale('en');
const Locale _ar = Locale('ar');

/// Neutral vendor, plainly a placeholder: "Shop A", a market.
const Vendor _shopA = Vendor(
  id: 'shop-a',
  nameEn: 'Shop A',
  nameAr: 'متجر أ',
  typeEn: 'Market',
  typeAr: 'بقالة',
  etaMinMinutes: 20,
  etaMaxMinutes: 30,
  deliveryFeePiasters: 1500,
  status: VendorStatus.open,
  hoursLineEn: 'Open 9:00 AM - 11:00 PM',
  hoursLineAr: 'مفتوح ٩:٠٠ ص - ١١:٠٠ م',
  categoriesEn: ['Groceries', 'Household'],
  categoriesAr: ['بقالة', 'منظفات'],
  fleet: DeliveryFleet.marketak,
  recentOrders: 40,
  isNew: false,
  branchName: 'Main branch',
  branchAddress: 'Street 12',
  branchPhones: ['0100 000 0000'],
);

const Vendor _shopB = Vendor(
  id: 'shop-b',
  nameEn: 'Shop B',
  nameAr: 'متجر ب',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 25,
  etaMaxMinutes: 35,
  deliveryFeePiasters: 2000,
  status: VendorStatus.busy,
  hoursLineEn: 'Open 10:00 AM - 12:00 AM',
  hoursLineAr: 'مفتوح ١٠:٠٠ ص - ١٢:٠٠ ص',
  categoriesEn: ['Grills', 'Sandwiches'],
  categoriesAr: ['مشويات', 'سندوتشات'],
  fleet: DeliveryFleet.vendor,
  recentOrders: 25,
  isNew: false,
);

const Vendor _shopC = Vendor(
  id: 'shop-c',
  nameEn: 'Shop C',
  nameAr: 'متجر ج',
  typeEn: 'Bakery',
  typeAr: 'مخبز',
  etaMinMinutes: 15,
  etaMaxMinutes: 25,
  deliveryFeePiasters: 1000,
  status: VendorStatus.open,
  hoursLineEn: 'Open 7:00 AM - 9:00 PM',
  hoursLineAr: 'مفتوح ٧:٠٠ ص - ٩:٠٠ م',
  categoriesEn: ['Bread', 'Sweets'],
  categoriesAr: ['عيش', 'حلويات'],
  fleet: DeliveryFleet.marketak,
  recentOrders: 10,
  isNew: true,
);

const MenuSection _popular = MenuSection(
  id: 'popular',
  nameEn: 'Popular',
  nameAr: 'الأكثر طلبًا',
);

const MenuSection _basics = MenuSection(
  id: 'basics',
  nameEn: 'Basics',
  nameAr: 'أساسيات',
);

const MenuSection _drinks = MenuSection(
  id: 'drinks',
  nameEn: 'Drinks',
  nameAr: 'مشروبات',
);

Product _item(int n, int pricePiasters, String section, {bool soldOut = false}) =>
    Product(
      id: 'item-$n',
      nameEn: 'Item $n',
      nameAr: 'منتج $n',
      sectionId: section,
      pricePiasters: pricePiasters,
      descriptionEn: 'One line about this item',
      descriptionAr: 'سطر عن المنتج',
      soldOut: soldOut,
    );

final List<Product> _products = [
  _item(1, 2500, 'popular'),
  _item(2, 1500, 'popular'),
  _item(3, 3200, 'basics'),
  _item(4, 900, 'basics'),
  _item(5, 1200, 'drinks'),
  _item(6, 1800, 'drinks'),
];

const HomeData _home = HomeData(
  addressEn: 'Al Arish',
  addressAr: 'العريش',
  cartItemCount: 2,
  activeOrder: null,
  lastOrder: null,
  promos: [],
  categories: [
    Category(id: 'restaurants', nameEn: 'Restaurants', nameAr: 'مطاعم'),
    Category(id: 'markets', nameEn: 'Markets', nameAr: 'أسواق'),
    Category(id: 'bakeries', nameEn: 'Bakeries', nameAr: 'مخابز'),
  ],
  vendors: [_shopA, _shopB, _shopC],
);

final VendorPageData _vendorPage = VendorPageData(
  vendor: _shopA,
  addressEn: 'Street 12',
  addressAr: 'شارع ١٢',
  phone: '0100 000 0000',
  sections: [_popular, _basics, _drinks],
  products: _products,
);

/// The catalog the store screenshots render. Generic on purpose, and it
/// carries no promo, no rating and no brand that is not Marketak's own.
class _NeutralCatalog implements CatalogRepository {
  const _NeutralCatalog();

  @override
  Future<HomeData> fetchHome() async => _home;

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async => _vendorPage;
}

/// A cart with two generic lines, so the cart screen shows a real cart
/// rather than its empty state.
InMemoryCartRepository _cart() => InMemoryCartRepository(
  seed: [
    CartVendorPart(
      vendor: _shopA,
      lines: [
        CartLine(product: _products[0], quantity: 1),
        CartLine(product: _products[1], quantity: 2),
      ],
    ),
  ],
);

PlacedOrder _order() => PlacedOrder(
  vendorCount: 1,
  itemCount: 3,
  totalPiasters: 7000,
  parts: [
    const PlacedOrderPart(
      vendorNameEn: 'Shop A',
      vendorNameAr: 'متجر أ',
      itemCount: 3,
      totalPiasters: 7000,
    ),
  ],
);

void main() {
  setUpAll(() async {
    await loadBrandFonts();
    // still frames: the tracking pulse and the cart animations are captured
    // at rest, so two runs cannot differ
    AppMotion.turnOffForTests();
  });
  tearDownAll(AppMotion.turnOnForTests);

  Future<void> capture(
    WidgetTester tester,
    Widget home,
    Locale locale,
    String name,
    List<LocalizationsDelegate<dynamic>> delegates, {
    double scrollPixels = 0,
  }) async {
    tester.view.physicalSize = _phone;
    tester.view.devicePixelRatio = _dpr;
    addTearDown(tester.view.reset);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          // no DEBUG ribbon in a screenshot that could reach a store
          debugShowCheckedModeBanner: false,
          locale: locale,
          theme: brandTestTheme(),
          localizationsDelegates: [
            ...delegates,
            // the home screen embeds the orders body, so its strings are
            // needed for every capture, not just the tracking one
            ...OrdersLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const [_en, _ar],
          home: home,
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    if (scrollPixels > 0) {
      // A long screen is shown from a real reading position instead of
      // being squeezed: the vendor page scrolls to its menu so the list
      // reads as a list, with the section chips pinned at the top.
      await tester.drag(
        find.byType(Scrollable).first,
        Offset(0, -scrollPixels),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
    }
    // Capture the rendered tree at Play's pixel size. matchesGoldenFile
    // writes at the logical size, which is 432 wide, so the image is taken
    // from the repaint boundary at the device pixel ratio instead: 432
    // logical by 2.5 gives exactly 1080 x 1920, nothing cropped.
    final image = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(boundary),
    );
    await tester.runAsync(() async {
      final ui.Image png = await image.toImage(pixelRatio: _dpr);
      final ByteData? bytes = await png.toByteData(
        format: ui.ImageByteFormat.png,
      );
      Directory('test/goldens/store').createSync(recursive: true);
      File(
        'test/goldens/store/$name.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  group('store screenshots', () {
    testWidgets('home', (tester) async {
      await capture(
        tester,
        HomeScreen(
          repository: const _NeutralCatalog(),
          ordersRepository: InMemoryOrdersRepository(),
          onTrackOrder: () {},
        ),
        _en,
        'store_home_en',
        CatalogLocalizations.localizationsDelegates,
      );
      await capture(
        tester,
        HomeScreen(
          repository: const _NeutralCatalog(),
          ordersRepository: InMemoryOrdersRepository(),
          onTrackOrder: () {},
        ),
        _ar,
        'store_home_ar',
        CatalogLocalizations.localizationsDelegates,
      );
    });

    testWidgets('menu', (tester) async {
      await capture(
        tester,
        VendorScreen(
          vendorId: _shopA.id,
          repository: const _NeutralCatalog(),
          cartRepository: _cart(),
          onViewCart: () {},
        ),
        _en,
        'store_menu_en',
        CatalogLocalizations.localizationsDelegates,
        scrollPixels: 530,
      );
      await capture(
        tester,
        VendorScreen(
          vendorId: _shopA.id,
          repository: const _NeutralCatalog(),
          cartRepository: _cart(),
          onViewCart: () {},
        ),
        _ar,
        'store_menu_ar',
        CatalogLocalizations.localizationsDelegates,
        scrollPixels: 530,
      );
    });

    testWidgets('cart', (tester) async {
      await capture(
        tester,
        CartScreen(
          viewModel: CartViewModel(
            cartRepository: _cart(),
            promoRepository: const FakePromoRepository(),
            ordersRepository: InMemoryOrdersRepository(),
          ),
          cartRepository: _cart(),
          promoRepository: const FakePromoRepository(),
          ordersRepository: InMemoryOrdersRepository(),
          addressLine: 'Street 12, building 3',
          etaLine: 'Al Arish · 8 min away',
        ),
        _en,
        'store_cart_en',
        CartLocalizations.localizationsDelegates,
        scrollPixels: 620,
      );
      await capture(
        tester,
        CartScreen(
          viewModel: CartViewModel(
            cartRepository: _cart(),
            promoRepository: const FakePromoRepository(),
            ordersRepository: InMemoryOrdersRepository(),
          ),
          cartRepository: _cart(),
          promoRepository: const FakePromoRepository(),
          ordersRepository: InMemoryOrdersRepository(),
          addressLine: 'شارع ١٢، عمارة ٣',
          etaLine: 'العريش · ٨ دقايق',
        ),
        _ar,
        'store_cart_ar',
        CartLocalizations.localizationsDelegates,
        scrollPixels: 620,
      );
    });

    testWidgets('tracking', (tester) async {
      Future<void> tracking(Locale locale, String name) async {
        final repository = InMemoryOrdersRepository(
          now: () => DateTime(2026, 12, 7, 20, 2),
        );
        await tester.runAsync(() => repository.placeOrder(_order()));
        final viewModel = OrderTrackingViewModel(
          repository: repository,
          now: () => DateTime(2026, 12, 7, 20, 4),
        );
        addTearDown(viewModel.dispose);
        await capture(
          tester,
          OrderTrackingScreen(repository: repository, viewModel: viewModel),
          locale,
          name,
          OrdersLocalizations.localizationsDelegates,
        );
      }

      await tracking(_en, 'store_track_en');
      await tracking(_ar, 'store_track_ar');
    });
  }, skip: _enabled ? false : 'set --dart-define=STORE_SHOTS=true to render');
}
