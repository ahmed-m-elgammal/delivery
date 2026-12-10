import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// The way out of a job a rider cannot do: the question he is asked before the
/// order leaves him, and the screen once the order is past the point where a
/// drop is possible (0155). Both languages. Every frame here is a state a real
/// order reaches through the app, so what the screenshots show is what a rider
/// sees.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> show(
    WidgetTester t,
    Locale locale, {
    Map<String, dynamic>? payload,
  }) async {
    final order = payload ?? card();
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...RiderLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderOrderScreen(
          order: RiderOrder.fromJson(order),
          actions: FakeActions([order]),
          onCall: null,
        ),
      ),
    );
    await t.pump();
  }

  Future<void> ask(WidgetTester t, Locale locale, String name) async {
    await show(t, locale);
    // the way out lives in the report sheet behind the flag now
    await t.tap(
      find.byTooltip(
        RiderLocalizations.of(t.element(find.byType(RiderOrderScreen)))
            .riderReportAction,
      ),
    );
    await t.pumpAndSettle();
    await t.tap(
      find.text(
        RiderLocalizations.of(t.element(find.byType(RiderOrderScreen)))
            .riderDropAction,
      ),
    );
    await t.pumpAndSettle();
    await expectLater(
      find.byType(AlertDialog),
      matchesGoldenFile('goldens/$name.png'),
    );
    await t.pumpWidget(const SizedBox());
  }

  /// A card at [payload]'s state, as the rider gets to it: no tap, no refusal
  /// learned from the server. If the action cannot succeed it is not drawn.
  Future<void> state(
    WidgetTester t,
    Locale locale,
    Map<String, dynamic> payload,
    String name,
  ) async {
    await show(t, locale, payload: payload);
    await expectLater(
      find.byType(RiderOrderScreen),
      matchesGoldenFile('goldens/$name.png'),
    );
    await t.pumpWidget(const SizedBox());
  }

  testWidgets('the question in English', (t) async {
    await ask(t, const Locale('en'), 'rider_drop_ask_en');
  });

  testWidgets('the question in Arabic', (t) async {
    await ask(t, const Locale('ar'), 'rider_drop_ask_ar');
  });

  testWidgets('picked up, in English', (t) async {
    await state(
      t,
      const Locale('en'),
      card(status: 'picked_up'),
      'rider_drop_past_pickup_en',
    );
  });

  testWidgets('picked up, in Arabic', (t) async {
    await state(
      t,
      const Locale('ar'),
      card(status: 'picked_up'),
      'rider_drop_past_pickup_ar',
    );
  });

  testWidgets('still at ready, but the order fee is written, in English', (
    t,
  ) async {
    // the other way an order goes past the point of no return: another bag of
    // it was delivered and the ledger moved. The chip still says ready, and
    // that is true - this bag is at the counter - but the money has moved.
    await state(
      t,
      const Locale('en'),
      cardFeeLedgered(),
      'rider_drop_ledgered_en',
    );
  });
}
