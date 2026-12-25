import 'package:auth/auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

class _GuestFailsGateway extends _Gateway {
  _GuestFailsGateway() : super(null);

  @override
  Future<void> continueAsGuest() async => throw const AuthFailed();
}

class _Gateway implements AuthGateway {
  _Gateway(this.error);
  Exception? error;

  Future<void> _go() async {
    if (error != null) throw error!;
  }

  @override
  Future<void> signInWithGoogle() => _go();

  @override
  Future<void> signInWithApple() => _go();

  @override
  Future<void> continueAsGuest() async {}
}

void main() {
  // The three "fits a WxH window" tests below are assertions about layout, and
  // flutter_test's default font is not the app's: it draws every glyph as a
  // fixed-width box, so the same sentence is far wider than it is on a phone.
  // With that font the 320x840 case overflowed by 111 px and the same window
  // fitted once the brand fonts were loaded - a failure about the test's font,
  // not about the screen. Everything visual in this repo renders through the
  // harness for this reason; these do too now.
  setUpAll(loadBrandFonts);

  Future<void> pump(
    WidgetTester tester,
    LoginViewModel vm,
    List<LoginOutcome> seen,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...AuthLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AuthLocalizations.supportedLocales,
        home: LoginScreen(onContinue: (_, o) => seen.add(o), viewModel: vm),
      ),
    );
    await tester.pump();
  }

  const failure = "Sign-in didn't go through. Please try again.";

  testWidgets('a failed sign-in shows the line and re-enables the buttons', (
    tester,
  ) async {
    final seen = <LoginOutcome>[];
    final vm = LoginViewModel(gateway: _Gateway(const AuthFailed()));
    await pump(tester, vm, seen);
    expect(find.text(failure), findsNothing);
    await tester.tap(find.text('Continue with Apple'));
    await tester.pump();
    await tester.pump();
    expect(find.text(failure), findsOneWidget);
    expect(vm.loading, isFalse);
    expect(seen, isEmpty);
    await tester.tap(find.text('Continue with Google'));
    await tester.pump();
    await tester.pump();
    expect(find.text(failure), findsOneWidget);
  });

  testWidgets('a dismissed sheet is silent and the user can try again', (
    tester,
  ) async {
    final gateway = _Gateway(const AuthCancelled());
    final seen = <LoginOutcome>[];
    final vm = LoginViewModel(gateway: gateway);
    await pump(tester, vm, seen);
    await tester.tap(find.text('Continue with Google'));
    await tester.pump();
    await tester.pump();
    expect(find.text(failure), findsNothing);
    expect(vm.failed, isFalse);
    expect(seen, isEmpty);
    gateway.error = null;
    await tester.tap(find.text('Continue with Google'));
    await tester.pump();
    await tester.pump();
    expect(seen, [LoginOutcome.google]);
  });

  testWidgets('the failure line clears on the next attempt', (tester) async {
    final gateway = _Gateway(const AuthFailed());
    final seen = <LoginOutcome>[];
    final vm = LoginViewModel(gateway: gateway);
    await pump(tester, vm, seen);
    await tester.tap(find.text('Continue with Apple'));
    await tester.pump();
    await tester.pump();
    expect(find.text(failure), findsOneWidget);
    gateway.error = null;
    await tester.tap(find.text('Continue with Apple'));
    await tester.pump();
    await tester.pump();
    expect(find.text(failure), findsNothing);
    expect(seen, [LoginOutcome.apple]);
  });

  testWidgets('guest link still works after a failure', (tester) async {
    final seen = <LoginOutcome>[];
    final vm = LoginViewModel(gateway: _Gateway(const AuthFailed()));
    await pump(tester, vm, seen);
    await tester.tap(find.text('Continue with Apple'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Explore as guest'));
    await tester.pump();
    await tester.pump();
    expect(seen, [LoginOutcome.guest]);
  });

  test('a failed guest continue shows the failure line too', () async {
    final vm = LoginViewModel(gateway: _GuestFailsGateway());
    await vm.exploreAsGuest();
    expect(vm.failed, isTrue);
    expect(vm.outcome, isNull);
    vm.dispose();
  });

  testWidgets('a build Google will not accept says so, not "try again"', (
    tester,
  ) async {
    final seen = <LoginOutcome>[];
    final vm = LoginViewModel(
      gateway: _Gateway(
        const AuthMisconfigured(
          code: 'clientConfigurationError',
          detail: 'DEVELOPER_ERROR',
        ),
      ),
    );
    await pump(tester, vm, seen);
    await tester.tap(find.text('Continue with Google'));
    await tester.pump();
    await tester.pump();
    expect(vm.misconfigured, isTrue);
    expect(
      find.text(
        "Google sign-in isn't set up for this version of the app. "
        'Please update the app and try again.',
      ),
      findsOneWidget,
    );
    expect(find.text(failure), findsNothing);
  });

  // The misconfigured sentence is the longest one the screen shows, and it is
  // the only failure the person holding the phone can act on. On a short window
  // it used to overflow the column by 19 px, which clips the sentence or pushes
  // the buttons off the bottom - so the screen has to survive a small phone with
  // its actions still reachable.
  for (final size in const [Size(320, 568), Size(360, 640)]) {
    testWidgets(
      'the misconfigured sentence fits a ${size.width.toInt()}x${size.height.toInt()} window with the buttons reachable',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final seen = <LoginOutcome>[];
        final vm = LoginViewModel(
          gateway: _Gateway(
            const AuthMisconfigured(
              code: 'clientConfigurationError',
              detail: 'DEVELOPER_ERROR',
            ),
          ),
        );
        await pump(tester, vm, seen);
        await tester.tap(find.text('Continue with Google'));
        await tester.pump();
        await tester.pump();

        // an overflow is thrown as an exception by the framework, so this is
        // the assertion that the layout fits
        expect(tester.takeException(), isNull);
        expect(
          find.text(
            "Google sign-in isn't set up for this version of the app. "
            'Please update the app and try again.',
          ),
          findsOneWidget,
        );
        // the two ways in and the guest link are on the screen, not below a fold
        expect(find.text('Continue with Google'), findsOneWidget);
        expect(find.text('Continue with Apple'), findsOneWidget);
        expect(find.text('Explore as guest'), findsOneWidget);
        final screen = tester.getSize(find.byType(Scaffold));
        for (final label in [
          'Continue with Google',
          'Continue with Apple',
          'Explore as guest',
        ]) {
          final box = tester.getRect(find.text(label));
          expect(
            box.bottom,
            lessThanOrEqualTo(screen.height),
            reason: '$label ends below the window',
          );
        }
      },
    );
  }

  // The stress band: a large text scale with the longest sentence the screen
  // ever shows, at 400 wide and again at 320 where that sentence wraps taller.
  // 700 and 840 are the two heights the old height switch used to divide the
  // screen at, so both are kept here as the places an overflow would show up
  // first.
  for (final size in const [Size(400, 700), Size(400, 840), Size(320, 840)]) {
    testWidgets(
      'the misconfigured sentence fits a ${size.width.toInt()}x${size.height.toInt()} window at a 1.3 text scale',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final seen = <LoginOutcome>[];
        final vm = LoginViewModel(
          gateway: _Gateway(
            const AuthMisconfigured(
              code: 'clientConfigurationError',
              detail: 'DEVELOPER_ERROR',
            ),
          ),
        );
        await pump(tester, vm, seen);
        await tester.tap(find.text('Continue with Google'));
        await tester.pump();
        await tester.pump();

        // an overflow is thrown as an exception by the framework, so this is
        // the assertion that the layout fits at this height and scale
        expect(tester.takeException(), isNull);
        expect(
          find.text(
            "Google sign-in isn't set up for this version of the app. "
            'Please update the app and try again.',
          ),
          findsOneWidget,
        );
        // The badge is measured, not assumed: it is the one piece of the screen
        // that used to be squeezed to make a tight window fit, and at a 1.5
        // scale it shrank to about a quarter of its size. It keeps its designed
        // size now - the column grows and the screen scrolls instead - so this
        // is the assertion that catches a squeeze coming back.
        final badge = tester.getSize(find.byKey(loginBadgeBlockKey));
        expect(
          badge.height,
          greaterThanOrEqualTo(128),
          reason: 'the badge block is being squeezed',
        );
        final screen = tester.getSize(find.byType(Scaffold));
        for (final label in [
          'Continue with Google',
          'Continue with Apple',
          'Explore as guest',
        ]) {
          final box = tester.getRect(find.text(label));
          expect(
            box.bottom,
            lessThanOrEqualTo(screen.height),
            reason: '$label ends below the window',
          );
        }
      },
    );
  }

  testWidgets('a failure that never reached the server names the connection', (
    tester,
  ) async {
    final seen = <LoginOutcome>[];
    final vm = LoginViewModel(
      gateway: _Gateway(const AuthNetworkFailed(detail: 'SocketException')),
    );
    await pump(tester, vm, seen);
    await tester.tap(find.text('Continue with Google'));
    await tester.pump();
    await tester.pump();
    expect(vm.networkFailure, isTrue);
    expect(
      find.text(
        "We couldn't reach the server. Check your connection and try again.",
      ),
      findsOneWidget,
    );
    expect(find.text(failure), findsNothing);
  });
}
