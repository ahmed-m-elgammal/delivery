import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

/// Phone frames of the rider home and the role check, English and Arabic.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> frame(
    WidgetTester tester,
    Locale locale,
    String name,
    Widget home,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...RiderLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: RiderLocalizations.supportedLocales,
        home: home,
      ),
    );
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  const en = Locale('en');
  const ar = Locale('ar');
  final home = RiderHomeScreen(onSignOut: () {});

  testWidgets('rider home English', (t) => frame(t, en, 'rider_home_en', home));
  testWidgets('rider home Arabic reads right to left', (t) async {
    await frame(t, ar, 'rider_home_ar', home);
    expect(
      Directionality.of(t.element(find.byType(RiderHomeScreen))),
      TextDirection.rtl,
    );
  });
}
