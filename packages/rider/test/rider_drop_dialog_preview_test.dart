import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// The way out of a job a rider cannot do: the question he is asked before the
/// order leaves him, and the line he gets when the server answers that the food
/// is already with him (0155). Both languages, and the refusal on the screen it
/// appears on, because that line is the only thing standing between him and a
/// job he cannot hand back.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> show(
    WidgetTester t,
    Locale locale, {
    Object? dropStep,
  }) async {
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
          order: RiderOrder.fromJson(card()),
          actions: FakeActions([card()], dropStep: dropStep),
          onCall: null,
        ),
      ),
    );
    await t.pump();
  }

  Future<void> ask(WidgetTester t, Locale locale, String name) async {
    await show(t, locale);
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

  Future<void> refused(WidgetTester t, Locale locale, String name) async {
    await show(t, locale, dropStep: const AfterPickupException());
    final l10n = RiderLocalizations.of(t.element(find.byType(RiderOrderScreen)));
    await t.tap(find.text(l10n.riderDropAction));
    await t.pumpAndSettle();
    await t.tap(find.text(l10n.riderDropConfirm));
    await t.pumpAndSettle();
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

  testWidgets('the refusal past pickup in English', (t) async {
    await refused(t, const Locale('en'), 'rider_drop_refused_en');
  });

  testWidgets('the refusal past pickup in Arabic', (t) async {
    await refused(t, const Locale('ar'), 'rider_drop_refused_ar');
  });
}
