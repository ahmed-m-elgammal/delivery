import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/home_body.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:test_harness/test_harness.dart';

/// The orders read with no signal: it fails, the way a phone with no bars does.
/// Without this seam the home has no orders read at all, which is a state no
/// phone reaches - and it leaves the hero reserved, drawing a blank gap under
/// the search bar in the frame.
class _NoOrders implements OrdersRepository {
  const _NoOrders();

  @override
  Future<OrdersData> fetchOrders() async => throw StateError('no signal');

  @override
  ValueListenable<int> get revision => ValueNotifier<int>(0);

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) async =>
      throw StateError('no signal');

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => null;

  @override
  Future<void> cancelOrder() async {}
}

/// The offline home (idea 11) in both languages: the shops the phone kept, the
/// banner that says how old they are, and Call on each card.
class _Offline extends CatalogRepository {
  const _Offline();

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) =>
      throw Exception('no signal');

  @override
  Future<VendorPageData> fetchVendor(String vendorId) =>
      throw Exception('no signal');
}

void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(WidgetTester tester, Locale locale, String name) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    const cache = PrefsHomeCache();
    await cache.write(
      HomeData(
        addressEn: 'El Salam St, Al Arish',
        addressAr: 'شارع السلام، العريش',
        cartItemCount: 0,
        activeOrder: null,
        lastOrder: null,
        promos: const [],
        vendorKinds: const [
          VendorKind(
            code: 'restaurant',
            codes: ['restaurant'],
            nameEn: 'Restaurants',
            nameAr: 'مطاعم',
          ),
          VendorKind(
            code: 'market',
            codes: ['market', 'grocery'],
            nameEn: 'Market',
            nameAr: 'ماركت',
          ),
        ],
        vendors: const [
          Vendor(
            id: 'abu-tarek',
            nameEn: 'Abu Tarek Restaurant',
            nameAr: 'مطعم أبو طارق',
            typeEn: 'Restaurant',
            typeAr: 'مطعم',
            etaMinMinutes: 25,
            etaMaxMinutes: 35,
            deliveryFeePiasters: 1500,
            status: VendorStatus.open,
            hoursLineEn: 'Open 9:00 AM - 11:00 PM',
            hoursLineAr: 'مفتوح 9:00 ص - 11:00 م',
            categoriesEn: ['Falafel', 'Grills', 'Tagines'],
            categoriesAr: ['فلافل', 'مشويات', 'طواجن'],
            fleet: DeliveryFleet.vendor,
            branchPhones: ['0100 123 4567'],
          ),
          Vendor(
            id: 'zaghoul',
            nameEn: 'Zaghoul Market',
            nameAr: 'زغلول ماركت',
            typeEn: 'Market',
            typeAr: 'ماركت',
            etaMinMinutes: 15,
            etaMaxMinutes: 25,
            deliveryFeePiasters: 1200,
            status: VendorStatus.open,
            hoursLineEn: 'Open 8:00 AM - 11:00 PM',
            hoursLineAr: 'مفتوح 8:00 ص - 11:00 م',
            categoriesEn: ['Groceries', 'Produce'],
            categoriesAr: ['بقالة', 'خضار وفاكهة'],
            fleet: DeliveryFleet.marketak,
            branchPhones: ['0100 765 4321'],
          ),
          Vendor(
            id: 'closed-restaurant',
            nameEn: 'Closed Restaurant',
            nameAr: 'مطعم مقفول',
            typeEn: 'Restaurant',
            typeAr: 'مطعم',
            typeCode: 'restaurant',
            etaMinMinutes: 20,
            etaMaxMinutes: 30,
            deliveryFeePiasters: 1000,
            status: VendorStatus.closed,
            hoursLineEn: 'Opens 7:00 AM',
            hoursLineAr: 'يفتح ٧ صباحًا',
            categoriesEn: ['Grills'],
            categoriesAr: ['مشويات'],
            fleet: DeliveryFleet.marketak,
          ),
        ],
      ),
      DateTime.now().subtract(const Duration(hours: 2)),
    );
    final vm = HomeViewModel(
      repository: const _Offline(),
      cache: cache,
      orders: OrdersViewModel(repository: const _NoOrders()),
    );
    await vm.load();
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: CatalogLocalizations.localizationsDelegates,
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: Scaffold(
          body: HomeBody(
            vm: vm,
            repository: const _Offline(),
            onCall: (_) {},
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheGoldenImages(
        tester.element(find.byType(HomeBody)),
        const [
          AssetImage(
            'assets/brand/marketak_icon.png',
            package: 'shared_ui',
          ),
          AssetImage('assets/kinds/restaurant.png', package: 'shared_ui'),
          AssetImage('assets/kinds/market.png', package: 'shared_ui'),
        ],
      );
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final l10n = CatalogLocalizations.of(tester.element(find.byType(HomeBody)));
    expect(find.text(l10n.statusOpen), findsNothing);
    expect(find.text(l10n.statusBusy), findsNothing);
    expect(find.text(l10n.statusClosed), findsNothing);
    expect(find.text(l10n.openWhenLastCheckedTitle), findsOneWidget);
    expect(find.text(l10n.closedWhenLastCheckedTitle), findsOneWidget);
    expect(find.text(l10n.openNowTitle), findsNothing);
    expect(find.text(l10n.closedNowTitle), findsNothing);
    await expectLater(
      find.byType(HomeBody),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('offline home, English', (tester) async {
    await preview(tester, const Locale('en'), 'home_offline_en');
  });

  testWidgets('offline home, Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'home_offline_ar');
  });
}
