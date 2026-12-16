import 'dart:convert';

import 'package:auth/auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A gateway whose Apple sign-in answers the way the backend does when the
/// project has the provider switched off.
class _AppleDisabledGateway implements AuthGateway {
  @override
  Future<void> signInWithApple() async => throw const AuthProviderDisabled();

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> continueAsGuest() async {}
}

/// The settings body Supabase answers with.
String _settings({bool apple = false}) {
  return jsonEncode({
    'external': {'email': true, 'google': true, 'apple': apple},
  });
}

ProviderGate _gate({required bool apple}) {
  return ProviderGate(
    SupabaseProviderAvailability(
      url: 'https://example.supabase.co',
      publishableKey: 'sb_publishable_test',
      client: MockClient((_) async => http.Response(_settings(apple: apple), 200)),
    ),
  );
}

void main() {
  group('the gate', () {
    test('says a switched-off Apple provider is not allowed', () async {
      expect(await _gate(apple: false).allows(SocialProvider.apple), isFalse);
    });

    test('allows a provider the server has on', () async {
      expect(await _gate(apple: true).allows(SocialProvider.apple), isTrue);
    });
  });

  group('the screen', () {
    test('the view model names a switched-off provider, not a flaky sign-in',
        () async {
      final vm = LoginViewModel(gateway: _AppleDisabledGateway());
      await vm.signInWithApple();
      expect(vm.failed, isTrue);
      expect(vm.providerDisabled, isTrue);
    });

    test('a plain failure is not reported as a disabled provider', () async {
      final vm = LoginViewModel(gateway: _FailingGateway());
      await vm.signInWithApple();
      expect(vm.failed, isTrue);
      expect(vm.providerDisabled, isFalse);
    });

    testWidgets('the screen says Apple is not switched on yet', (tester) async {
      final vm = LoginViewModel(gateway: _AppleDisabledGateway());
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            ...AuthLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AuthLocalizations.supportedLocales,
          home: LoginScreen(onContinue: (_, _) {}, viewModel: vm),
        ),
      );
      await tester.tap(find.text('Continue with Apple'));
      // the screen carries a looping animation, so pumpAndSettle never returns:
      // pump the frame that starts the attempt, then the frame that shows its
      // answer
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        find.text('Apple sign-in isn\'t switched on yet. '
            'Please use another way in.'),
        findsOneWidget,
      );
      // the generic line is not what a switched-off provider shows
      expect(
        find.text('Sign-in didn\'t go through. Please try again.'),
        findsNothing,
      );
    });
  });
}

class _FailingGateway implements AuthGateway {
  @override
  Future<void> signInWithApple() async => throw const AuthFailed();

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> continueAsGuest() async {}
}
