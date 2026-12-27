import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:test_harness/test_harness.dart';

/// Tracking previews: the wireframe-4 state (two parts, one delivered,
/// one on the way) and a just-placed order, EN and AR, phone and
/// tablet (Ali 52780749).
PlacedOrder orderOf(int count) => PlacedOrder(
  vendorCount: count,
  itemCount: count + 1,
  totalPiasters: 21500,
  parts: [
    for (final v in [
      ('Abu Tarek Restaurant', 'مطعم أبو طارق', 16000),
      ('Zaghloul Market', 'زغلول ماركت', 4000),
      ('Al Salam Pharmacy', 'صيدلية السلام', 1500),
    ].take(count))
      PlacedOrderPart(
        vendorNameEn: v.$1,
        vendorNameAr: v.$2,
        itemCount: 1,
        totalPiasters: v.$3,
      ),
  ],
);

/// The in-memory repository with the dashboard's support number set, so the
/// previews show the Call and WhatsApp controls a configured dashboard draws.
/// The fake repository has no settings of its own.
const _supportNumber = '+201025846123';

/// The same tracking with the dashboard's support number set.
OrderTrackingDetail withSupport(OrderTrackingDetail detail) =>
    OrderTrackingDetail(
      displayId: detail.displayId,
      vendorCount: detail.vendorCount,
      itemCount: detail.itemCount,
      totalPiasters: detail.totalPiasters,
      itemsTotalPiasters: detail.itemsTotalPiasters,
      deliveryFeePiasters: detail.deliveryFeePiasters,
      discountPiasters: detail.discountPiasters,
      paymentMethod: detail.paymentMethod,
      etaEn: detail.etaEn,
      etaAr: detail.etaAr,
      parts: detail.parts,
      cancelWindowMin: detail.cancelWindowMin,
      helpWhatsappNumber: _supportNumber,
    );

class _SupportTracking extends InMemoryOrdersRepository {
  _SupportTracking({super.now});

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async {
    final detail = await super.fetchActiveOrderTracking();
    return detail == null ? null : withSupport(detail);
  }
}

/// A repository that always returns the same tracking detail, for a state
/// the in-memory order cannot reach in one test run (delivered).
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

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name, {
    required bool justPlaced,
    bool cancelled = false,
    int parts = 2,
    OrderTrackingDetail? detail,
    Size size = const Size(1170, 4200),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final InMemoryOrdersRepository repository = detail == null
        ? _SupportTracking(now: () => DateTime(2025, 12, 3, 20, 2))
        : _FixedTrackingRepository(detail);
    if (justPlaced) {
      await tester.runAsync(() => repository.placeOrder(orderOf(parts)));
      if (cancelled) await tester.runAsync(repository.cancelOrder);
    }
    // no clock to pin: the cancel row follows the shop's answer (0363)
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
          // nothing has accepted the bag: cancel is still open
          viewModel: viewModel,
          // the app's launcher, stubbed: the preview shows the Call and
          // WhatsApp controls a configured build draws
          onOpenLink: (_) {},
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    // explicit pumps, not pumpAndSettle: the current step pulses forever
    // while motion is on, and the view model arms its cancel-window timer,
    // so settling is not a thing this screen does. Advance past the timer,
    // then take the frame.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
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
  // the card only draws where one rider collects for the whole order, so the
  // two-vendor shots above show the plain total row and this one shows the card
  testWidgets('cash at the door English', (t) async {
    await preview(
      t,
      en,
      'tracking_cash_en',
      justPlaced: false,
      detail: withSupport(singleVendorTracking()),
    );
  });
  testWidgets('cash at the door Arabic', (t) async {
    await preview(
      t,
      ar,
      'tracking_cash_ar',
      justPlaced: false,
      detail: withSupport(singleVendorTracking()),
    );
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

  testWidgets('tracking cancelled English', (t) async {
    await preview(
      t,
      en,
      'tracking_cancelled_en',
      justPlaced: true,
      cancelled: true,
    );
  });
  testWidgets('tracking cancelled Arabic', (t) async {
    await preview(
      t,
      ar,
      'tracking_cancelled_ar',
      justPlaced: true,
      cancelled: true,
    );
  });
  testWidgets('tracking delivered English', (t) async {
    await preview(
      t,
      en,
      'tracking_delivered_en',
      justPlaced: false,
      detail: withSupport(deliveredTracking()),
    );
  });
  testWidgets('tracking delivered Arabic', (t) async {
    await preview(
      t,
      ar,
      'tracking_delivered_ar',
      justPlaced: false,
      detail: withSupport(deliveredTracking()),
    );
  });
  testWidgets('tracking three vendors English', (t) async {
    await preview(
      t,
      en,
      'tracking_three_vendors_en',
      justPlaced: true,
      parts: 3,
    );
  });
  testWidgets('tracking three vendors Arabic', (t) async {
    await preview(
      t,
      ar,
      'tracking_three_vendors_ar',
      justPlaced: true,
      parts: 3,
    );
  });
}
