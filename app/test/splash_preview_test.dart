import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';
import 'package:test_harness/test_harness.dart';

/// Full-screen phone-size previews of the splash screen in both
/// languages. These PNGs are the screenshots sent to Ali for review
/// (screen-per-PR rule, Telegram 52201666), so they must render real
/// fonts and the real brand theme.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name, {
    // tablet previews pass 2502 px wide (834 logical, Ali 52780749)
    Size size = const Size(1170, 2532),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    // runAsync so the Lottie composition and the PNG decode complete
    // with real I/O; the splash hold timer is on the fake clock and
    // stays well below its 2.2s fire time
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MarketakApp(locale: locale, theme: brandTestTheme()),
      );
      await precacheImage(
        const AssetImage(
          'assets/brand/marketak_mark.png',
          package: 'shared_ui',
        ),
        tester.element(find.byType(Navigator)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
    });
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('splash preview English', (tester) async {
    await preview(tester, const Locale('en'), 'splash_en');
  });

  testWidgets('splash preview Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'splash_ar');
  });

  testWidgets('splash preview English tablet', (tester) async {
    await preview(
      tester,
      const Locale('en'),
      'splash_tablet_en',
      size: const Size(2502, 2532),
    );
  });

  testWidgets('splash preview Arabic tablet', (tester) async {
    await preview(
      tester,
      const Locale('ar'),
      'splash_tablet_ar',
      size: const Size(2502, 2532),
    );
  });
}
