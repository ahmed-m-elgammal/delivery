import 'dart:io';

import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

class _MapCatalogue extends FakeCatalogRepository {
  const _MapCatalogue();

  @override
  Future<List<Vendor>> fetchVendorsForMap({
    double? nearLat,
    double? nearLon,
  }) async => const [
    Vendor(
      id: 'abu-tarek',
      nameEn: 'Abu Tarek Restaurant',
      nameAr: 'مطعم أبو طارق',
      typeEn: 'Restaurant',
      typeAr: 'مطعم',
      etaMinMinutes: 20,
      etaMaxMinutes: 20,
      deliveryFeePiasters: 2500,
      status: VendorStatus.open,
      hoursLineEn: '',
      hoursLineAr: '',
      categoriesEn: [],
      categoriesAr: [],
      fleet: DeliveryFleet.marketak,
      latitude: 31.1315,
      longitude: 33.7985,
    ),
  ];
}

void main() {
  setUpAll(() async {
    await loadBrandFonts();
    AppMotion.turnOffForTests();
  });
  tearDownAll(AppMotion.turnOnForTests);

  for (final locale in [const Locale('en'), const Locale('ar')]) {
    testWidgets(
      'home map retains cart and list toggle (${locale.languageCode})',
      (tester) async {
        tester.view.physicalSize = const Size(1170, 2532);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final cache = Directory.systemTemp.createTempSync('browse-map-test-');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
        messenger.setMockMethodCallHandler(
          pathProvider,
          (_) async => cache.path,
        );
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 5));
          messenger.setMockMethodCallHandler(pathProvider, null);
          cache.deleteSync(recursive: true);
        });
        var cartTaps = 0;
        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              theme: brandTestTheme(),
              localizationsDelegates: const [
                ...CatalogLocalizations.localizationsDelegates,
                ...LocationLocalizations.localizationsDelegates,
                ...OrdersLocalizations.localizationsDelegates,
              ],
              supportedLocales: CatalogLocalizations.supportedLocales,
              home: Builder(
                builder: (context) => HomeScreen(
                  repository: const _MapCatalogue(),
                  ordersRepository: InMemoryOrdersRepository(),
                  cartRepository: InMemoryCartRepository.fixture(),
                  onViewCart: () => cartTaps++,
                  mapCreditText: LocationLocalizations.of(context)
                      .mapAttribution,
                  mapTilesUrl: '../location/test/fixtures/arish_tiny.pmtiles',
                ),
              ),
            ),
          );
          final context = tester.element(find.byType(HomeScreen));
          final l10n = CatalogLocalizations.of(context);
          await precacheGoldenImages(
            context,
            const [
              AssetImage(
                'assets/brand/marketak_icon.png',
                package: 'shared_ui',
              ),
            ],
          );
          await Future<void>.delayed(AppDuration.medium * 2);
          await tester.pump();
          await tester.pump();
          await tester.tap(find.byTooltip(l10n.vendorMapShow));
          // File reads and vector tile decoding are real async work. Wait for
          // the map widget before taking the next real frame for its tiles.
          for (var i = 0; i < 16; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 125));
            await tester.pump();
          }
          expect(find.byType(MapPinsView), findsOneWidget);
          final headerCart = find.byType(AppCartButton);
          final map = tester.getRect(find.byType(MapPinsView));
          expect(tester.getRect(headerCart).bottom, lessThanOrEqualTo(map.top));
          expect(
            find.descendant(of: headerCart, matching: find.byType(Badge)),
            findsOneWidget,
          );
          expect(find.byTooltip(l10n.vendorMapHide), findsOneWidget);
          expect(tester.takeException(), isNull);
          final pinsView = tester.widget<MapPinsView>(find.byType(MapPinsView));
          expect(pinsView.feed.arrived, isTrue);
          expect(pinsView.feed.outstanding, isZero);
        });
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(
            'goldens/home_map_header_${locale.languageCode}.png',
          ),
        );
        final context = tester.element(find.byType(HomeScreen));
        final l10n = CatalogLocalizations.of(context);
        await tester.tap(find.byType(AppCartButton));
        expect(cartTaps, 1);
        await tester.tap(find.byTooltip(l10n.vendorMapHide));
        await tester.pump();
        expect(find.byType(MapPinsView), findsNothing);
      },
    );
  }
}
