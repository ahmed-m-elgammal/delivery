import 'dart:io';

import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/presentation/widgets/vendor_map_pieces.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

class _MapCatalogue extends FakeCatalogRepository {
  const _MapCatalogue(this.vendors);

  final List<Vendor> vendors;

  @override
  Future<List<Vendor>> fetchVendorsForMap({
    double? nearLat,
    double? nearLon,
  }) async => vendors;
}

Vendor _vendor(String id, {required double? lat, required double? lon}) =>
    Vendor(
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

Future<void> _pumpMap(
  WidgetTester tester, {
  required Locale locale,
  required List<Vendor> vendors,
  LocationFix? customerPoint,
}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final cache = Directory.systemTemp.createTempSync('vendor-map-controls-');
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
          repository: _MapCatalogue(vendors),
          creditText: '© OpenStreetMap contributors',
          customerPoint: customerPoint,
          tilesUrl: '../location/test/fixtures/arish_tiny.pmtiles',
        ),
      ),
    ),
  );
  for (var i = 0; i < 24; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 125)),
    );
    await tester.pump();
    if (find.byType(MapPinsView).evaluate().isNotEmpty && i >= 8) break;
  }
  expect(find.byType(MapPinsView), findsOneWidget);
}

void main() {
  setUpAll(() async {
    await loadBrandFonts();
    AppMotion.turnOffForTests();
  });
  tearDownAll(AppMotion.turnOnForTests);

  testWidgets(
    'Fit all and My location move the camera without covering overlays',
    (tester) async {
      const customer = LocationFix(latitude: 31.1330, longitude: 33.8040);
      const first = (id: 'first', lat: 31.1308, lon: 33.7972);
      const second = (id: 'second', lat: 31.1314, lon: 33.7982);
      await _pumpMap(
        tester,
        locale: const Locale('en'),
        customerPoint: customer,
        vendors: [
          _vendor(first.id, lat: first.lat, lon: first.lon),
          _vendor(second.id, lat: second.lat, lon: second.lon),
          _vendor('outside', lat: 30.0915, lon: 31.3272),
        ],
      );
      final context = tester.element(find.byType(VendorMapBody));
      final l10n = CatalogLocalizations.of(context);
      final controller = tester
          .widget<MapPinsView>(find.byType(MapPinsView))
          .controller;
      expect(
        controller.camera.center.latitude,
        closeTo(customer.latitude, 1e-6),
      );
      expect(controller.camera.zoom, VendorMapViewModel.customerZoom);

      final fitAll = find.byTooltip(l10n.vendorMapFitAll);
      final myLocation = find.byTooltip(l10n.vendorMapMyLocation);
      expect(fitAll, findsOneWidget);
      expect(myLocation, findsOneWidget);
      final note = find.byType(UnplacedNote);
      expect(note, findsOneWidget);
      expect(tester.getRect(note).overlaps(tester.getRect(fitAll)), isFalse);

      // Tap a pin to open its card and check the card stays clear of the
      // controls as well.
      final mapRect = tester.getRect(find.byType(MapPinsView));
      final pinOffset = controller.camera.latLngToScreenOffset(
        LatLng(first.lat, first.lon),
      );
      await tester.tapAt(mapRect.topLeft + pinOffset);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byType(VendorMapCard), findsOneWidget);
      expect(
        tester
            .getRect(find.byType(VendorMapCard))
            .overlaps(tester.getRect(fitAll)),
        isFalse,
      );

      await tester.tap(fitAll);
      await tester.pump();
      await tester.pump();
      final bounds = controller.camera.visibleBounds;
      expect(bounds.contains(LatLng(first.lat, first.lon)), isTrue);
      expect(bounds.contains(LatLng(second.lat, second.lon)), isTrue);
      expect(
        controller.camera.center.latitude,
        isNot(closeTo(customer.latitude, 1e-3)),
      );

      await tester.tap(myLocation);
      await tester.pump();
      await tester.pump();
      expect(
        controller.camera.center.latitude,
        closeTo(customer.latitude, 1e-6),
      );
      expect(
        controller.camera.center.longitude,
        closeTo(customer.longitude, 1e-6),
      );
      expect(controller.camera.zoom, VendorMapViewModel.customerZoom);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('two shops thirteen kilometres apart open with both on screen', (
    tester,
  ) async {
    // 0.117 degrees of latitude is about 13 km. Opening on the midpoint at a
    // fixed z15 showed the empty ground between them and neither pin.
    const south = (id: 'south', lat: 31.1316, lon: 33.7984);
    const north = (id: 'north', lat: 31.2486, lon: 33.7984);
    await _pumpMap(
      tester,
      locale: const Locale('en'),
      vendors: [
        _vendor(south.id, lat: south.lat, lon: south.lon),
        _vendor(north.id, lat: north.lat, lon: north.lon),
      ],
    );
    final controller = tester
        .widget<MapPinsView>(find.byType(MapPinsView))
        .controller;
    final visible = controller.camera.visibleBounds;
    expect(
      visible.contains(LatLng(south.lat, south.lon)),
      isTrue,
      reason: 'the opening view has to contain the shops it pins',
    );
    expect(visible.contains(LatLng(north.lat, north.lon)), isTrue);
    expect(
      controller.camera.zoom,
      lessThan(VendorMapViewModel.clusterZoom),
      reason: 'it fitted the pair out, rather than opening at z15',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'without a customer point My location is hidden and labels are localized',
    (tester) async {
      const shop = (id: 'shop', lat: 31.1316, lon: 33.7984);
      await _pumpMap(
        tester,
        locale: const Locale('ar'),
        vendors: [_vendor(shop.id, lat: shop.lat, lon: shop.lon)],
      );
      final context = tester.element(find.byType(VendorMapBody));
      final l10n = CatalogLocalizations.of(context);
      final controller = tester
          .widget<MapPinsView>(find.byType(MapPinsView))
          .controller;
      // One shop is a point to fit, so the fit cannot beat the opening
      // ceiling. The fit's padding shifts the centre a few metres to keep the
      // pin inside the padded box, so what matters is that the shop is on
      // screen, not that it sits on the raw viewport's centre.
      expect(controller.camera.zoom, VendorMapViewModel.clusterZoom);
      expect(
        controller.camera.visibleBounds.contains(LatLng(shop.lat, shop.lon)),
        isTrue,
      );
      expect(find.byTooltip(l10n.vendorMapFitAll), findsOneWidget);
      expect(l10n.vendorMapFitAll, isNot('Fit all'));
      expect(find.byTooltip(l10n.vendorMapMyLocation), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
