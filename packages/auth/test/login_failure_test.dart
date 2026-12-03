import 'package:auth/auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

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
  Future<void> pump(
    WidgetTester tester,
    LoginViewModel vm,
    List<LoginOutcome> seen,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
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

  test('a failed guest continue does not show the sign-in line', () async {
    final vm = LoginViewModel(gateway: _GuestFailsGateway());
    await vm.exploreAsGuest();
    expect(vm.failed, isFalse);
    expect(vm.outcome, isNull);
    vm.dispose();
  });
}
