import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// The login screen fills whatever window it is given.
///
/// It used to switch between two layouts at 840 logical height, and the cramped
/// side of the switch had no flexible gap under the taglines: the column packed
/// against the top and left up to a third of the screen empty below the legal
/// footer, which also rode up onto the floating background icons. Every ordinary
/// Android phone sat on that side (Ali's is 360x820, the 400x800 previews were
/// captured on it), so the break was the screen a Play tester saw first.
///
/// These tests fail on that layout. They measure the two things a person sees:
/// the gap under the footer and the room above the badge.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> pumpAt(
    WidgetTester tester,
    Size size, {
    Locale locale = const Locale('en'),
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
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
    await tester.pump();
  }

  // 360x820 is Ali's phone (the one the broken screenshot came from). 400x800
  // is where the previews and the goldens sit. The rest are ordinary Android
  // heights on either side of the old 840 switch.
  for (final size in const [
    Size(360, 820),
    Size(400, 800),
    Size(360, 780),
    Size(360, 700),
    Size(412, 915),
    Size(390, 844),
  ]) {
    final name = '${size.width.toInt()}x${size.height.toInt()}';
    for (final locale in const [Locale('en'), Locale('ar')]) {
      testWidgets('$name ${locale.languageCode}: the footer sits on the '
          'bottom edge', (tester) async {
        await pumpAt(tester, size, locale: locale);
        expect(tester.takeException(), isNull);
        final screen = tester.getRect(find.byType(Scaffold));
        // The legal footer is the last Text in the column; it is a Text.rich,
        // so its copy cannot be matched by find.text in both languages.
        final footer = tester.getRect(find.byType(Text).last);
        // The only thing allowed under the footer is the window padding, so the
        // screen has no dead band at the bottom whatever its height.
        expect(
          screen.bottom - footer.bottom,
          lessThanOrEqualTo(AppSpacing.lg + 1),
          reason: 'the screen leaves a dead band under the footer at $name',
        );
        expect(
          screen.bottom - footer.bottom,
          greaterThanOrEqualTo(0),
          reason: 'the footer runs off the bottom at $name',
        );
      });

      testWidgets('$name ${locale.languageCode}: the badge block sits in the '
          'upper part, not jammed against the status bar', (tester) async {
        await pumpAt(tester, size, locale: locale);
        final screen = tester.getRect(find.byType(Scaffold));
        final badge = tester.getRect(find.byKey(loginBadgeBlockKey));
        expect(
          badge.top,
          greaterThanOrEqualTo(screen.height * 0.08),
          reason: 'the badge block is packed against the top at $name',
        );
        expect(
          badge.top,
          lessThanOrEqualTo(screen.height * 0.35),
          reason: 'the badge block has sunk too far down the screen at $name',
        );
        // 92 * 1.4 for the badge square plus the app name under it: the size the
        // design calls for, never squeezed to make a window fit.
        expect(
          badge.height,
          greaterThanOrEqualTo(128),
          reason: 'the badge block is being squeezed at $name',
        );
      });
    }
  }

  // A small phone at a large text scale cannot hold the content, and the screen
  // scrolls rather than overflowing - but the badge still keeps its size and the
  // two ways in are still reachable without pushing anything off the bottom.
  testWidgets('a 320x568 phone at a 1.3 scale scrolls instead of overflowing', (
    tester,
  ) async {
    await pumpAt(tester, const Size(320, 568), textScale: 1.3);
    expect(tester.takeException(), isNull);
    final badge = tester.getRect(find.byKey(loginBadgeBlockKey));
    expect(badge.height, greaterThanOrEqualTo(128));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(
      scroll.position.maxScrollExtent,
      greaterThan(0),
      reason: 'the window is too small for the content, so it has to scroll',
    );
    for (final label in [
      'Continue with Apple',
      'Continue with Google',
      'Explore as guest',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
  });
}
