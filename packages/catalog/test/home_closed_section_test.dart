import 'package:catalog/catalog.dart';
import 'package:catalog/l10n/catalog_localizations_ar.dart';
import 'package:catalog/l10n/catalog_localizations_en.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:test_harness/test_harness.dart';

/// A closed shop has its own place on home, in both languages.
///
/// The bug this covers: home listed Popular, New and "Open now near you", and
/// open now leaves closed shops out. A closed shop with no recent orders and
/// not flagged new therefore appeared nowhere at all, so a customer could not
/// find it and the shop could not say when it opens again.
void main() {
  final opensAt = DateTime(2026, 12, 24, 7);

  Vendor shop({
    required VendorStatus status,
    int recentOrders = 0,
    bool isNew = false,
  }) => Vendor(
    id: 'masmak',
    nameEn: 'Masmak El Reeh',
    nameAr: 'مسمط الريح',
    typeEn: 'Restaurant',
    typeAr: 'مطعم',
    typeCode: 'restaurant',
    opensAt: status == VendorStatus.closed ? opensAt : null,
    etaMinMinutes: 25,
    etaMaxMinutes: 35,
    deliveryFeePiasters: 2500,
    status: status,
    hoursLineEn: 'Opens 7:00 AM',
    hoursLineAr: 'يفتح 7:00 ص',
    categoriesEn: const ['Grills'],
    categoriesAr: const ['مشويات'],
    fleet: DeliveryFleet.marketak,
    // neither popular nor new: nothing else on home would show this shop
    recentOrders: recentOrders,
    isNew: isNew,
  );

  Future<void> pumpHome(
    WidgetTester tester,
    String languageCode,
    List<Vendor> vendors,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(languageCode),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...OrdersLocalizations.localizationsDelegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: HomeScreen(
          repository: _StubCatalog(vendors),
          ordersRepository: InMemoryOrdersRepository(),
        ),
      ),
    );
    // the fixture read and the screen's own short timers (the promo carousel,
    // the offer popup) have to finish before the tree is disposed
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
  }

  for (final (languageCode, l10n) in [
    ('en', CatalogLocalizationsEn() as CatalogLocalizations),
    ('ar', CatalogLocalizationsAr() as CatalogLocalizations),
  ]) {
    testWidgets(
      'a closed shop lists under closed now and says when it opens '
      '($languageCode)',
      (tester) async {
        final closed = shop(status: VendorStatus.closed);
        await pumpHome(tester, languageCode, [closed]);

        // the section exists, and the shop is in it
        expect(find.text(l10n.closedNowTitle), findsOneWidget);
        expect(find.text(closed.name(languageCode)), findsOneWidget);

        // and it reads as closed, with the reason it cannot be ordered from
        expect(find.text(l10n.statusClosed), findsOneWidget);
        expect(
          find.text(
            l10n.vendorCardOpensAt(
              AppDateFormat.time(opensAt, languageCode),
            ),
          ),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets('no closed section when every shop is open', (tester) async {
    await pumpHome(tester, 'en', [
      shop(status: VendorStatus.open, recentOrders: 12),
    ]);

    expect(find.text(CatalogLocalizationsEn().closedNowTitle), findsNothing);
  });
}

/// One read of the home data, and nothing else: the vendor page is never
/// opened here.
class _StubCatalog extends CatalogRepository {
  const _StubCatalog(this.vendors);

  final List<Vendor> vendors;

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) async => HomeData(
    addressEn: '',
    addressAr: '',
    cartItemCount: 0,
    activeOrder: null,
    lastOrder: null,
    promos: const [],
    vendors: vendors,
  );

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async =>
      throw UnimplementedError();
}
