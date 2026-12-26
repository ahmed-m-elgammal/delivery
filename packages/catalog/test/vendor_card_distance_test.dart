import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/home_view_model.dart';
import 'package:catalog/src/presentation/widgets/vendor_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// Idea 7 (26 Dec 2026): the shop card's meta line carries the distance when
/// the app knows where the customer is, and reads exactly as it does today
/// when it does not. The number is the server's `distance_m`, the same column
/// the map's cards print, so the two screens cannot disagree.

Vendor _vendor({double? distanceMeters}) => Vendor(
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
  categoriesEn: const ['Falafel', 'Grills'],
  categoriesAr: const ['فلافل', 'مشويات'],
  fleet: DeliveryFleet.marketak,
  distanceMeters: distanceMeters,
);

Widget _host(Vendor vendor, Locale locale, TextDirection direction) =>
    MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        ...CatalogLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: Directionality(
        textDirection: direction,
        child: Scaffold(body: VendorCard(vendor: vendor)),
      ),
    );

/// A catalog that answers one home read and records the point it was asked
/// with, so the view model's own decision is what the test reads.
class _RecordingCatalog extends CatalogRepository {
  _RecordingCatalog();

  double? askedLat;
  double? askedLon;
  int reads = 0;

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) async {
    reads++;
    askedLat = nearLat;
    askedLon = nearLon;
    return HomeData(
      addressEn: 'El Salam St',
      addressAr: 'شارع السلام',
      cartItemCount: 0,
      activeOrder: null,
      lastOrder: null,
      promos: const [],
      vendors: [_vendor(distanceMeters: 1200)],
    );
  }

  @override
  Future<VendorPageData> fetchVendor(String vendorId) =>
      throw UnimplementedError();
}

void main() {
  testWidgets('English: the distance joins the meta line', (tester) async {
    await tester.pumpWidget(
      _host(
        _vendor(distanceMeters: 1200),
        const Locale('en'),
        TextDirection.ltr,
      ),
    );
    await tester.pump();
    expect(find.text('25-35 min · 15 EGP · 1.2 km'), findsOneWidget);
  });

  testWidgets('Arabic: the same line, in Arabic, right to left', (tester) async {
    await tester.pumpWidget(
      _host(
        _vendor(distanceMeters: 1200),
        const Locale('ar'),
        TextDirection.rtl,
      ),
    );
    await tester.pump();
    expect(find.text('25-35 دقيقة · 15 ج.م · 1.2 كم'), findsOneWidget);
  });

  testWidgets('no point behind the card: the line is exactly today\'s', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(_vendor(), const Locale('en'), TextDirection.ltr),
    );
    await tester.pump();
    expect(find.text('25-35 min · 15 EGP'), findsOneWidget);
    // no placeholder, no zero
    expect(find.textContaining('km'), findsNothing);
    expect(find.textContaining('0.0'), findsNothing);
  });

  test('the home read asks with the customer\'s point when there is one', () async {
    final catalog = _RecordingCatalog();
    final vm = HomeViewModel(
      repository: catalog,
      addressPointLoader: () async =>
          const LocationFix(latitude: 31.13, longitude: 33.80),
    );
    await vm.load();
    expect(catalog.askedLat, 31.13);
    expect(catalog.askedLon, 33.80);
    expect(vm.data!.vendors.single.distanceMeters, 1200);
  });

  test('no saved point: the read asks with none, and no card invents one', () async {
    final catalog = _RecordingCatalog();
    final vm = HomeViewModel(
      repository: catalog,
      addressPointLoader: () async => null,
    );
    await vm.load();
    expect(catalog.askedLat, isNull);
    expect(catalog.askedLon, isNull);
  });
}
