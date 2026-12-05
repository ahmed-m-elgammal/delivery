import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// The orders list and order tracking skeletons in both languages, for
/// Ali's screenshot sheet. Motion is off so the capture is a still
/// frame and the pump settles.
void main() {
  setUpAll(() async {
    await loadBrandFonts();
    AppMotion.turnOffForTests();
  });
  tearDownAll(AppMotion.turnOnForTests);

  Future<void> shot(
    WidgetTester tester,
    Locale locale,
    String name,
    Widget skeleton,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: OrdersLocalizations.supportedLocales,
        home: Scaffold(body: skeleton),
      ),
    );
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('orders skeleton English', (tester) async {
    await shot(tester, const Locale('en'), 'skeleton_orders_en',
        const OrdersSkeleton());
  });

  testWidgets('orders skeleton Arabic', (tester) async {
    await shot(tester, const Locale('ar'), 'skeleton_orders_ar',
        const OrdersSkeleton());
  });

  testWidgets('tracking skeleton English', (tester) async {
    await shot(tester, const Locale('en'), 'skeleton_tracking_en',
        const TrackingSkeleton());
  });

  testWidgets('tracking skeleton Arabic', (tester) async {
    await shot(tester, const Locale('ar'), 'skeleton_tracking_ar',
        const TrackingSkeleton());
  });
}
