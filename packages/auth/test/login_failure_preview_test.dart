import 'package:auth/auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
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
    final vm = LoginViewModel(gateway: _FailingGateway());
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
          home: LoginScreen(onContinue: (_, _) {}, viewModel: vm),
        ),
      );
      await precacheImage(
        const AssetImage(
          'assets/brand/marketak_mark.png',
          package: 'shared_ui',
        ),
        tester.element(find.byType(Navigator)),
      );
      await tester.tap(find.byType(AppButton).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    });
    // let the failed attempt settle and the button fade back in
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('login failure preview English', (tester) async {
    await preview(tester, const Locale('en'), 'login_failure_en');
  });

  testWidgets('login failure preview Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'login_failure_ar');
  });

  testWidgets('login failure preview English tablet', (tester) async {
    await preview(
      tester,
      const Locale('en'),
      'login_failure_tablet_en',
      size: const Size(2502, 2532),
    );
  });

  testWidgets('login failure preview Arabic tablet', (tester) async {
    await preview(
      tester,
      const Locale('ar'),
      'login_failure_tablet_ar',
      size: const Size(2502, 2532),
    );
  });
}

class _FailingGateway implements AuthGateway {
  @override
  Future<void> signInWithGoogle() async => throw const AuthFailed();

  @override
  Future<void> signInWithApple() async => throw const AuthFailed();

  @override
  Future<void> continueAsGuest() async {}
}
