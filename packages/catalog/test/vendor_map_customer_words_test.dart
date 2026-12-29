import 'dart:io';

import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// What the map says to the customer.
///
/// Ali, 29 Dec 2026, on a screenshot of the map: "why me as customer want to
/// see this. 5 shops are not on the map." A shop the map cannot place is still
/// a shop the customer can order from, and how many of them there are is the
/// platform's business, not theirs. So the map draws the shops it can place and
/// says nothing at all about the ones it cannot: the list, one tap away, is
/// every shop. These tests hold it to that, in both languages.
class _Catalogue extends FakeCatalogRepository {
  const _Catalogue(this.vendors);

  final List<Vendor> vendors;

  @override
  Future<List<Vendor>> fetchVendorsForMap({
    double? nearLat,
    double? nearLon,
  }) async => vendors;
}

Vendor _vendor(String id, {double? lat, double? lon}) => Vendor(
  id: id,
  nameEn: id,
  nameAr: id,
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 20,
  etaMaxMinutes: 20,
  deliveryFeePiasters: 2500,
  status: VendorStatus.open,
  hoursLineEn: '',
  hoursLineAr: '',
  categoriesEn: const [],
  categoriesAr: const [],
  fleet: DeliveryFleet.marketak,
  latitude: lat,
  longitude: lon,
);

/// Arish: inside the ground the tile archive holds.
const _inArish = (lat: 31.1316, lon: 33.7984);

/// Heliopolis: about 250 km outside it, so no tile exists under it.
const _outOfArish = (lat: 30.0915, lon: 31.3272);

Future<void> _pumpMap(
  WidgetTester tester, {
  required Locale locale,
  required List<Vendor> vendors,
  VoidCallback? onShowList,
}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final cache = Directory.systemTemp.createTempSync('vendor-map-words-');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
  messenger.setMockMethodCallHandler(pathProvider, (_) async => cache.path);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    messenger.setMockMethodCallHandler(pathProvider, null);
    cache.deleteSync(recursive: true);
  });
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      theme: brandTestTheme(),
      localizationsDelegates: const [
        ...CatalogLocalizations.localizationsDelegates,
        ...LocationLocalizations.localizationsDelegates,
      ],
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: Scaffold(
        body: VendorMapBody(
          repository: _Catalogue(vendors),
          creditText: '© OpenStreetMap contributors',
          onShowList: onShowList,
          tilesUrl: '../location/test/fixtures/arish_tiny.pmtiles',
        ),
      ),
    ),
  );
  // the archive is a real file read, so the map needs real time to open
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 125)),
    );
    await tester.pump();
    if (find.byType(MapPinsView).evaluate().isNotEmpty) break;
    if (find.byType(AppEmptyState).evaluate().isNotEmpty && i >= 8) break;
  }
}

void main() {
  setUpAll(() async {
    await loadBrandFonts();
    AppMotion.turnOffForTests();
  });
  tearDownAll(AppMotion.turnOnForTests);

  // Ali's case: five pins, and five shops he can order from that the map could
  // not place. The five he can see are the answer; the five he cannot are ours.
  for (final locale in [const Locale('en'), const Locale('ar')]) {
    testWidgets(
      'the map never says how many shops it could not place '
      '(${locale.languageCode})',
      (tester) async {
        await _pumpMap(
          tester,
          locale: locale,
          vendors: [
            _vendor('first', lat: _inArish.lat, lon: _inArish.lon),
            _vendor('second', lat: _inArish.lat + 0.004, lon: _inArish.lon),
            _vendor('no-point-1'),
            _vendor('no-point-2'),
            _vendor(
              'far-off',
              lat: _outOfArish.lat,
              lon: _outOfArish.lon,
            ),
          ],
        );

        final map = find.byType(MapPinsView);
        expect(map, findsOneWidget);
        expect(
          tester.widget<MapPinsView>(map).pins.length,
          2,
          reason: 'the shops that can be placed are the ones on the map',
        );
        // the three it cannot place are not a message, in either language
        expect(find.textContaining('not on the map'), findsNothing);
        expect(find.textContaining('on the map yet'), findsNothing);
        expect(find.textContaining('على الخريطة'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  // The rare one: nothing at all can be placed. An empty map would say there
  // are no shops, which is false, so the screen points at the list where they
  // all are, and still says nothing about why the map is empty.
  for (final locale in [const Locale('en'), const Locale('ar')]) {
    testWidgets(
      'a map with nothing to place sends the customer to the list '
      '(${locale.languageCode})',
      (tester) async {
        var askedForTheList = 0;
        await _pumpMap(
          tester,
          locale: locale,
          vendors: [
            _vendor('no-point-1'),
            _vendor('no-point-2'),
            _vendor('far-off', lat: _outOfArish.lat, lon: _outOfArish.lon),
          ],
          onShowList: () => askedForTheList++,
        );

        final context = tester.element(find.byType(VendorMapBody));
        final l10n = CatalogLocalizations.of(context);
        expect(find.byType(AppEmptyState), findsOneWidget);
        expect(find.text(l10n.vendorMapOnTheList), findsOneWidget);
        expect(
          find.textContaining('location yet'),
          findsNothing,
          reason: 'a shop with no point is our gap, not a thing to tell them',
        );
        expect(find.textContaining('map area'), findsNothing);
        expect(find.textContaining('على الخريطة'), findsNothing);

        await tester.tap(find.text(l10n.vendorMapHide));
        expect(askedForTheList, 1);
      },
    );
  }
}
