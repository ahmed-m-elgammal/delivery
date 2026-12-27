import 'package:core/core.dart';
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
    // runAsync lets the PNG decode with real I/O; keep fake time below the
    // 400ms flash guard so the preview captures the splash itself.
    await tester.pumpWidget(
      MarketakApp(locale: locale, theme: brandTestTheme()),
    );
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/splash/splash_rider.png'),
        tester.element(find.byType(Navigator)),
      );
    });
    await tester.pump(AppDuration.splash - AppDuration.short);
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
