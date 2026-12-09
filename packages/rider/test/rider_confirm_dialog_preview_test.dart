import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// The delivered confirmation, where a rider says he has taken cash. The most
/// consequential sentence in the app, so it gets a frame of its own.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> frame(
    WidgetTester t,
    Locale locale,
    String name, {
    bool totalUnknown = false,
  }) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    final full = card(status: 'on_the_way', totalUnknown: totalUnknown);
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
          order: RiderOrder.fromJson(full),
          actions: FakeActions([full]),
          onCall: null,
        ),
      ),
    );
    await t.pump();
    // the step is a swipe now, and the drag runs the way the language reads
    await t.drag(
      find.byType(AppSwipeConfirm),
      Offset(locale.languageCode == 'ar' ? -400 : 400, 0),
    );
    await t.pumpAndSettle();
    await expectLater(
      find.byType(AlertDialog),
      matchesGoldenFile('goldens/$name.png'),
    );
    await t.pumpWidget(const SizedBox());
  }

  testWidgets('the confirmation in English', (t) async {
    await frame(t, const Locale('en'), 'rider_confirm_en');
  });
  testWidgets('the confirmation in Arabic', (t) async {
    await frame(t, const Locale('ar'), 'rider_confirm_ar');
  });

  testWidgets('the confirmation when the fee is not yet decided, English',
      (t) async {
    await frame(
      t,
      const Locale('en'),
      'rider_confirm_feeopen_en',
      totalUnknown: true,
    );
  });
  testWidgets('the confirmation when the fee is not yet decided, Arabic',
      (t) async {
    await frame(
      t,
      const Locale('ar'),
      'rider_confirm_feeopen_ar',
      totalUnknown: true,
    );
  });
}
