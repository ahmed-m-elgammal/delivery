import 'package:auth/auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpLogin(
    WidgetTester tester, {
    required void Function(BuildContext, LoginOutcome) onContinue,
    LoginViewModel? viewModel,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AuthLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AuthLocalizations.supportedLocales,
        home: LoginScreen(onContinue: onContinue, viewModel: viewModel),
      ),
    );
    await tester.pump();
  }

  testWidgets('google button continues with the google outcome', (
    tester,
  ) async {
    LoginOutcome? seen;
    await pumpLogin(tester, onContinue: (_, o) => seen = o);
    await tester.tap(find.text('Continue with Google'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(seen, LoginOutcome.google);
  });

  testWidgets('guest link continues with the guest outcome', (tester) async {
    LoginOutcome? seen;
    await pumpLogin(tester, onContinue: (_, o) => seen = o);
    await tester.tap(find.text('Explore as guest'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(seen, LoginOutcome.guest);
  });

  testWidgets('double tap while loading starts only one attempt', (
    tester,
  ) async {
    var calls = 0;
    final vm = LoginViewModel(gateway: _CountingGateway(() => calls++));
    await pumpLogin(tester, onContinue: (_, _) {}, viewModel: vm);
    await tester.tap(find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(calls, 1);
  });
}

class _CountingGateway implements AuthGateway {
  _CountingGateway(this.onCall);
  final void Function() onCall;

  @override
  Future<void> signInWithGoogle() async {
    onCall();
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  @override
  Future<void> continueAsGuest() async {
    onCall();
  }
}
