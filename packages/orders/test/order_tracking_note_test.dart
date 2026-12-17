// The note the customer wrote comes back to them on their own order.
//
// The order read selected an explicit column list with no note in it, so the
// tracking screen had nothing to say. The column is in the read (0235's shape,
// orders.note from 0232), the mapper hands it over, and the screen says it
// back: their words, under the status line, so they can check what the kitchen
// and the rider were told.
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

const _note = 'Please ring twice, the lift is broken.';

class _FixedRepository extends InMemoryOrdersRepository {
  _FixedRepository(this.detail);

  final OrderTrackingDetail? detail;

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => detail;
}

OrderTrackingDetail _detail({String? note}) => OrderTrackingDetail(
  displayId: '1042',
  vendorCount: 1,
  itemCount: 1,
  totalPiasters: 3000,
  etaEn: 'About 25 min',
  etaAr: 'حوالي 25 دقيقة',
  cancelWindowMin: 5,
  note: note,
  parts: [
    OrderPartTracking(
      vendorNameEn: 'Abu Tarek',
      vendorNameAr: 'أبو طارق',
      itemCount: 1,
      totalPiasters: 3000,
      flow: deliveryFlow,
      acceptedAt: null,
      events: [
        OrderStepEvent(code: 'placed', at: DateTime(2026, 12, 17, 20, 0)),
      ],
    ),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  OrderTrackingDetail detail, {
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        ...OrdersLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: OrdersLocalizations.supportedLocales,
      home: OrderTrackingScreen(repository: _FixedRepository(detail)),
    ),
  );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 500)),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(AppMotion.turnOffForTests);
  tearDownAll(AppMotion.turnOnForTests);

  testWidgets('the tracking screen says the note back', (t) async {
    await _pump(t, _detail(note: _note));
    expect(find.text('Your note'), findsOneWidget);
    expect(find.text(_note), findsOneWidget);
  });

  testWidgets('an order with no note says nothing', (t) async {
    await _pump(t, _detail());
    expect(find.text('Your note'), findsNothing);
    expect(find.text(_note), findsNothing);
  });

  testWidgets('the Arabic screen labels it in Arabic', (t) async {
    await _pump(t, _detail(note: _note), locale: const Locale('ar'));
    expect(find.text('ملاحظتك'), findsOneWidget);
    expect(find.text(_note), findsOneWidget);
  });
}
