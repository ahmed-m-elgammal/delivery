import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// The loading skeletons as Ali sees them while a screen loads, in both
/// languages (screen-per-PR rule, Telegram 52201666). Motion is off
/// (AppMotion.turnOffForTests) so each capture is a still frame of the
/// sweep and the pump settles.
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
          ...CatalogLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: Scaffold(body: skeleton),
      ),
    );
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('home skeleton English', (tester) async {
    await shot(tester, const Locale('en'), 'skeleton_home_en',
        const HomeSkeleton());
  });

  testWidgets('home skeleton Arabic', (tester) async {
    await shot(tester, const Locale('ar'), 'skeleton_home_ar',
        const HomeSkeleton());
  });

  testWidgets('vendor skeleton English', (tester) async {
    await shot(tester, const Locale('en'), 'skeleton_vendor_en',
        const VendorSkeleton());
  });

  testWidgets('vendor skeleton Arabic', (tester) async {
    await shot(tester, const Locale('ar'), 'skeleton_vendor_ar',
        const VendorSkeleton());
  });
}
