import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/vendor_card.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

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
      // the brand theme carries the Arabic font as well as the Latin one, so
      // the Arabic preview is words rather than boxes
      theme: brandTestTheme(),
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
  // the previews below are the images sent for review, so they render the real
  // brand fonts rather than boxes
  setUpAll(loadBrandFonts);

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

  test('a point outside the served ground asks with none', () async {
    // Cairo: a real address, and ground this app has no shops or tiles on
    final catalog = _RecordingCatalog();
    final vm = HomeViewModel(
      repository: catalog,
      addressPointLoader: () async =>
          const LocationFix(latitude: 30.04, longitude: 31.24),
    );
    await vm.load();
    expect(catalog.askedLat, isNull);
    expect(catalog.askedLon, isNull);
  });

  test('the point is read again when the address changes', () async {
    final catalog = _RecordingCatalog();
    var point = const LocationFix(latitude: 31.13, longitude: 33.80);
    final vm = HomeViewModel(
      repository: catalog,
      addressPointLoader: () async => point,
      addressPicker: () async => '4 Port Said St, Arish',
    );
    await vm.load();
    expect(catalog.askedLat, 31.13);

    // the customer picks another saved address, and the address book moves the
    // default point with it
    point = const LocationFix(latitude: 31.20, longitude: 33.90);
    await vm.changeAddress();
    expect(catalog.askedLat, 31.20);
    expect(catalog.askedLon, 33.90);
    expect(vm.addressLine, '4 Port Said St, Arish');
  });

  test('a refresh measures from the point the customer has now', () async {
    final catalog = _RecordingCatalog();
    var point = const LocationFix(latitude: 31.13, longitude: 33.80);
    final vm = HomeViewModel(
      repository: catalog,
      addressPointLoader: () async => point,
    );
    await vm.load();
    point = const LocationFix(latitude: 31.20, longitude: 33.90);
    await vm.refresh();
    expect(catalog.askedLat, 31.20);
    expect(catalog.askedLon, 33.90);
    expect(catalog.reads, 2);
  });

  testWidgets('under a kilometre the card says metres, not 0.0 km', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        _vendor(distanceMeters: 800),
        const Locale('en'),
        TextDirection.ltr,
      ),
    );
    await tester.pump();
    expect(find.text('25-35 min · 15 EGP · 800 m'), findsOneWidget);
  });

  testWidgets('Arabic says metres too', (tester) async {
    await tester.pumpWidget(
      _host(
        _vendor(distanceMeters: 800),
        const Locale('ar'),
        TextDirection.rtl,
      ),
    );
    await tester.pump();
    expect(find.text('25-35 دقيقة · 15 ج.م · 800 م'), findsOneWidget);
  });

  for (final (name, locale, direction, meters) in [
    ('en_before', const Locale('en'), TextDirection.ltr, null),
    ('en_after', const Locale('en'), TextDirection.ltr, 1200.0),
    ('ar_before', const Locale('ar'), TextDirection.rtl, null),
    ('ar_after', const Locale('ar'), TextDirection.rtl, 1200.0),
  ]) {
    testWidgets('preview: the card $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 700);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(_vendor(distanceMeters: meters), locale, direction),
      );
      await tester.pump();
      await expectLater(
        find.byType(VendorCard),
        matchesGoldenFile('goldens/distance_$name.png'),
      );
    });
  }

  for (final (name, locale, direction) in [
    ('English', const Locale('en'), TextDirection.ltr),
    ('Arabic', const Locale('ar'), TextDirection.rtl),
  ]) {
    testWidgets(
      'at 320 dp and 1.5x text the meta line still holds all three parts, $name',
      (tester) async {
        tester.view.physicalSize = const Size(960, 2400);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: _host(_vendor(distanceMeters: 1200), locale, direction),
          ),
        );
        await tester.pump();
        // the distance is the segment that used to vanish silently: the line
        // has to carry all three rather than ellipsise the last one away
        final paragraph = tester.renderObject<RenderParagraph>(
          find.textContaining(
            direction == TextDirection.ltr ? '1.2 km' : '1.2 كم',
          ),
        );
        expect(paragraph.didExceedMaxLines, isFalse);
      },
    );
  }
}
