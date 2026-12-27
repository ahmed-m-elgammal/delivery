import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:test_harness/test_harness.dart';

/// The customer's tracking screen with their own note for the order (0232).
///
/// The order read selected an explicit column list with no note in it, so the
/// screen where a customer checks what the kitchen and the rider were told
/// could not show what they wrote. These frames pin the note where it belongs:
/// under the status line, above the estimate, in both languages.
PlacedOrder _orderOf(int count) => PlacedOrder(
  vendorCount: count,
  itemCount: count + 1,
  totalPiasters: 21500,
  parts: [
    for (final v in [
      ('Abu Tarek Restaurant', 'مطعم أبو طارق', 16000),
      ('Zaghloul Market', 'زغلول ماركت', 4000),
    ].take(count))
      PlacedOrderPart(
        vendorNameEn: v.$1,
        vendorNameAr: v.$2,
        itemCount: 1,
        totalPiasters: v.$3,
      ),
  ],
);

/// The tracking read with the customer's note on it. The in-memory order has
/// none, so the note is put on the detail the way the mapper would.
OrderTrackingDetail _withNote(OrderTrackingDetail base, String note) =>
    OrderTrackingDetail(
      displayId: base.displayId,
      vendorCount: base.vendorCount,
      itemCount: base.itemCount,
      totalPiasters: base.totalPiasters,
      etaEn: base.etaEn,
      etaAr: base.etaAr,
      parts: base.parts,
      cancelWindowMin: base.cancelWindowMin,
      helpWhatsappNumber: base.helpWhatsappNumber,
      note: note,
    );

class _FixedTrackingRepository extends InMemoryOrdersRepository {
  _FixedTrackingRepository(this.detail);

  final OrderTrackingDetail detail;

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => detail;
}

void main() {
  setUpAll(() async {
    await loadBrandFonts();
    // still frames: the pulse and the connector are captured at rest
    AppMotion.turnOffForTests();
  });
  tearDownAll(AppMotion.turnOnForTests);

  Future<void> frame(
    WidgetTester tester,
    Locale locale,
    String name, {
    required String note,
  }) async {
    tester.view.physicalSize = const Size(1170, 4200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final seed = InMemoryOrdersRepository(now: () => DateTime(2025, 12, 3, 20, 2));
    await tester.runAsync(() => seed.placeOrder(_orderOf(2)));
    final base = (await tester.runAsync(seed.fetchActiveOrderTracking))!;
    final repository = _FixedTrackingRepository(_withNote(base, note));
    // no clock to pin: what the cancel row shows follows the shop's answer,
    // not the time (0363), and the seed above is where the order's own times
    // come from
    final viewModel = OrderTrackingViewModel(repository: repository);
    addTearDown(viewModel.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: OrdersLocalizations.supportedLocales,
        home: OrderTrackingScreen(
          repository: repository,
          viewModel: viewModel,
          // the app's launcher, stubbed: the frame shows the Call and WhatsApp
          // controls a configured build draws
          onOpenLink: (_) {},
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    // explicit pumps, not pumpAndSettle: the current step pulses forever while
    // motion is on, and the view model arms its cancel-window timer
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('tracking with the customer note English', (t) async {
    await frame(
      t,
      const Locale('en'),
      'tracking_note_en',
      note: 'Please ring twice, the lift is broken.',
    );
  });

  testWidgets('tracking with the customer note Arabic', (t) async {
    await frame(
      t,
      const Locale('ar'),
      'tracking_note_ar',
      note: 'خبط مرتين، الأسانسير بايظ.',
    );
  });
}
