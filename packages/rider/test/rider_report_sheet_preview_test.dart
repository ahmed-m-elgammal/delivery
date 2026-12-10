import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// The report sheet behind the flag in the app bar: the moves this build can
/// actually take, in both languages. Every row here does something; the reasons
/// that need a server-side path are not drawn until they exist.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> frame(WidgetTester t, Locale locale, String name) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...RiderLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderOrderScreen(
          order: RiderOrder.fromJson(card()),
          actions: FakeActions([card()]),
          onCall: null,
          onHelp: () {},
        ),
      ),
    );
    await t.pump();
    final l10n = RiderLocalizations.of(
      t.element(find.byType(RiderOrderScreen)),
    );
    await t.tap(find.byTooltip(l10n.riderReportAction));
    await t.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
    await t.pumpWidget(const SizedBox());
  }

  testWidgets(
    'the report sheet in English',
    (t) => frame(t, const Locale('en'), 'rider_report_sheet_en'),
  );
  testWidgets(
    'the report sheet in Arabic',
    (t) => frame(t, const Locale('ar'), 'rider_report_sheet_ar'),
  );
}
