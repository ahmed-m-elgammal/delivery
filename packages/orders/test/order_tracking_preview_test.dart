import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:test_harness/test_harness.dart';

/// Tracking previews: the wireframe-4 state (two parts, one delivered,
/// one on the way) and a just-placed order, EN and AR, phone and
/// tablet (Ali 52780749).
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name, {
    required bool justPlaced,
    Size size = const Size(1170, 4200),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final repository = InMemoryOrdersRepository(
      now: () => DateTime(2025, 12, 3, 20, 2),
    );
    if (justPlaced) {
      await tester.runAsync(
        () => repository.placeOrder(
          const PlacedOrder(
            vendorCount: 2,
            itemCount: 3,
            totalPiasters: 21500,
            parts: [
              PlacedOrderPart(
                vendorNameEn: 'Abu Tarek Restaurant',
                vendorNameAr: 'مطعم أبو طارق',
                itemCount: 2,
                totalPiasters: 16000,
              ),
              PlacedOrderPart(
                vendorNameEn: 'Zaghloul Market',
                vendorNameAr: 'زغلول ماركت',
                itemCount: 1,
                totalPiasters: 4000,
              ),
            ],
          ),
        ),
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: OrdersLocalizations.supportedLocales,
        home: OrderTrackingScreen(repository: repository),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  const tablet = Size(2502, 4200);
  const en = Locale('en');
  const ar = Locale('ar');

  testWidgets('tracking English', (t) async {
    await preview(t, en, 'tracking_en', justPlaced: false);
  });
  testWidgets('tracking Arabic', (t) async {
    await preview(t, ar, 'tracking_ar', justPlaced: false);
  });
  testWidgets('tracking English tablet', (t) async {
    await preview(t, en, 'tracking_tablet_en', justPlaced: false, size: tablet);
  });
  testWidgets('tracking Arabic tablet', (t) async {
    await preview(t, ar, 'tracking_tablet_ar', justPlaced: false, size: tablet);
  });
  testWidgets('tracking just placed English', (t) async {
    await preview(t, en, 'tracking_placed_en', justPlaced: true);
  });
  testWidgets('tracking just placed Arabic', (t) async {
    await preview(t, ar, 'tracking_placed_ar', justPlaced: true);
  });
}
