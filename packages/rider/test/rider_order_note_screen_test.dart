// The customer's note for the whole order, on the screen the rider runs the
// delivery from (0232 read by 0234).
//
// The address block above the items already has a label of its own
// ("Customer's note", 0156), so this one says "Order note": two labels that
// both sounded like the customer's would leave the rider guessing which is
// which. The placement under the items is what tells them apart.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

const _orderNote = 'Ring twice, the lift is broken.';
const _lineNote = 'no onions';

void main() {
  Future<void> show(
    WidgetTester t,
    Map<String, dynamic> body, {
    Locale locale = const Locale('en'),
  }) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderOrderScreen(
          order: RiderOrder.fromJson(body),
          actions: FakeActions([body]),
          onCall: (_) {},
        ),
      ),
    );
    await t.pump();
  }

  testWidgets('the order note is on the screen he carries the order from', (
    t,
  ) async {
    await show(t, {...card(), 'note': _orderNote});
    await t.scrollUntilVisible(find.text(_orderNote), 120);
    expect(find.text(_orderNote), findsOneWidget);
    expect(find.text('Order note'), findsOneWidget);
  });

  testWidgets('a line note does not make the order-note block appear', (
    t,
  ) async {
    await show(t, {
      ...card(),
      'lines': [
        {
          'name_ar': 'كفتة',
          'name_en': 'Kofta',
          'quantity': 2,
          'note': _lineNote,
        },
      ],
    });
    await t.scrollUntilVisible(find.text(_lineNote), 120);
    expect(find.text(_lineNote), findsOneWidget);
    expect(find.text('Order note'), findsNothing);
  });

  testWidgets('an order with no note draws no block', (t) async {
    await show(t, card());
    expect(find.text('Order note'), findsNothing);
  });

  testWidgets('the Arabic label says the same thing', (t) async {
    await show(t, {...card(), 'note': _orderNote}, locale: const Locale('ar'));
    await t.scrollUntilVisible(find.text('ملاحظة الطلب'), 120);
    expect(find.text('ملاحظة الطلب'), findsOneWidget);
    expect(find.text(_orderNote), findsOneWidget);
  });
}
