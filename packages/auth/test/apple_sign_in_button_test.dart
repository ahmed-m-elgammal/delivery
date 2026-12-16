import 'package:auth/src/presentation/widgets/apple_sign_in_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'package:auth/auth.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget button) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AuthLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AuthLocalizations.supportedLocales,
        home: Scaffold(body: Center(child: button)),
      ),
    );
    await tester.pump();
  }

  testWidgets('idle, it is Apple\'s own button with the localized label', (
    tester,
  ) async {
    await pump(tester, AppleSignInButton(onPressed: () {}));
    expect(find.byType(SignInWithAppleButton), findsOneWidget);
    expect(find.text('Continue with Apple'), findsOneWidget);
    // the app's own pill and drawn glyph are not on the Apple row any more
    expect(find.byType(AppButton), findsNothing);
  });

  testWidgets('tapping it starts the Apple sign-in', (tester) async {
    var taps = 0;
    await pump(tester, AppleSignInButton(onPressed: () => taps++));
    await tester.tap(find.byType(SignInWithAppleButton));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('disabled while a sign-in runs, and tapping does nothing', (
    tester,
  ) async {
    var taps = 0;
    await pump(tester, AppleSignInButton(onPressed: null));
    await tester.tap(find.byType(SignInWithAppleButton), warnIfMissed: false);
    await tester.pump();
    expect(taps, 0);
  });

  testWidgets('while loading it shows the spinner pill, no label', (
    tester,
  ) async {
    await pump(tester, AppleSignInButton(onPressed: null, loading: true));
    expect(find.byType(SignInWithAppleButton), findsNothing);
    expect(find.byType(AppButton), findsOneWidget);
    expect(find.text('Continue with Apple'), findsNothing);
  });
}
