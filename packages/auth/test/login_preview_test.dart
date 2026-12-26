import 'package:auth/auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// Full-screen phone-size previews of the login screen in both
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
    double pixelRatio = 3.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = pixelRatio;
    addTearDown(tester.view.reset);
    // runAsync so the Lottie composition and the mark PNG decode with
    // real I/O before the capture
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          theme: brandTestTheme(),
          localizationsDelegates: const [
            ...AuthLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AuthLocalizations.supportedLocales,
          home: LoginScreen(onContinue: (_, _) {}),
        ),
      );
      await precacheGoldenImages(
        tester.element(find.byType(Navigator)),
        const [
          AssetImage(
            'assets/brand/marketak_mark.png',
            package: 'shared_ui',
          ),
        ],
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

  testWidgets('login preview English', (tester) async {
    await preview(tester, const Locale('en'), 'login_en');
  });

  testWidgets('login preview Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'login_ar');
  });

  testWidgets('login preview English tablet', (tester) async {
    await preview(
      tester,
      const Locale('en'),
      'login_tablet_en',
      size: const Size(2502, 2532),
    );
  });

  testWidgets('login preview Arabic tablet', (tester) async {
    await preview(
      tester,
      const Locale('ar'),
      'login_tablet_ar',
      size: const Size(2502, 2532),
    );
  });

  // Ali's phone: 360x820 logical (the broken screenshot of 25 Dec 2026 came
  // from it). It sat just under the 840 switch that used to divide the screen,
  // so it rendered the cramped top-aligned layout - the badge block against the
  // status bar, the bottom third of the screen empty, the legal footer on top of
  // a background icon. Both languages are captured at this size so the fix
  // cannot regress without a picture failing.
  testWidgets('login preview English Ali phone 360x820', (tester) async {
    await preview(
      tester,
      const Locale('en'),
      'login_ali_en',
      size: const Size(720, 1640),
      pixelRatio: 2,
    );
  });

  testWidgets('login preview Arabic Ali phone 360x820', (tester) async {
    await preview(
      tester,
      const Locale('ar'),
      'login_ali_ar',
      size: const Size(720, 1640),
      pixelRatio: 2,
    );
  });

  // 400x800 logical, an ordinary Android phone on the same side of the old
  // switch: the same layout, captured at the size the previews use.
  testWidgets('login preview English 400x800', (tester) async {
    await preview(
      tester,
      const Locale('en'),
      'login_800_en',
      size: const Size(800, 1600),
      pixelRatio: 2,
    );
  });

  testWidgets('login preview Arabic 400x800', (tester) async {
    await preview(
      tester,
      const Locale('ar'),
      'login_800_ar',
      size: const Size(800, 1600),
      pixelRatio: 2,
    );
  });

  testWidgets('login preview English desktop', (tester) async {
    await preview(
      tester,
      const Locale('en'),
      'login_desktop_en',
      size: const Size(1440, 900),
      pixelRatio: 1,
    );
  });

  testWidgets('login preview Arabic desktop', (tester) async {
    await preview(
      tester,
      const Locale('ar'),
      'login_desktop_ar',
      size: const Size(1440, 900),
      pixelRatio: 1,
    );
  });
}
