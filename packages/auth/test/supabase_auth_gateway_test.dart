import 'dart:async';

import 'package:auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeBackend implements AuthBackend {
  final _controller = StreamController<void>.broadcast();
  SocialProvider? launched;
  bool launchResult = true;
  Object? launchError;
  Object? anonymousError;
  int anonymousCalls = 0;

  /// Called after launch so a test can play the deep link coming back.
  void Function()? onLaunch;

  @override
  Stream<void> get signedIn => _controller.stream;

  @override
  Future<bool> launchOAuth(SocialProvider provider) async {
    launched = provider;
    final error = launchError;
    if (error != null) throw error;
    onLaunch?.call();
    return launchResult;
  }

  @override
  Future<void> signInAnonymously() async {
    anonymousCalls++;
    final error = anonymousError;
    if (error != null) throw error;
  }

  void completeSignIn() => _controller.add(null);
}

void main() {
  late _FakeBackend backend;
  late SupabaseAuthGateway gateway;

  setUp(() {
    backend = _FakeBackend();
    gateway = SupabaseAuthGateway(
      backend,
      timeout: const Duration(milliseconds: 50),
    );
  });

  test('google completes when the backend reports a sign-in', () async {
    backend.onLaunch = () => Future<void>.microtask(backend.completeSignIn);
    await gateway.signInWithGoogle();
    expect(backend.launched, SocialProvider.google);
  });

  test('apple completes when the backend reports a sign-in', () async {
    backend.onLaunch = () => Future<void>.microtask(backend.completeSignIn);
    await gateway.signInWithApple();
    expect(backend.launched, SocialProvider.apple);
  });

  test('a sign-in that never comes back counts as dismissed', () async {
    expect(gateway.signInWithGoogle(), throwsA(isA<AuthCancelled>()));
  });

  test('a page that could not open is a failure', () async {
    backend.launchResult = false;
    expect(gateway.signInWithApple(), throwsA(isA<AuthFailed>()));
  });

  test('a backend error while launching is a failure', () async {
    backend.launchError = Exception('boom');
    expect(gateway.signInWithGoogle(), throwsA(isA<AuthFailed>()));
  });

  test('a failure already typed by the backend is passed through', () async {
    backend.launchError = const AuthFailed();
    expect(gateway.signInWithApple(), throwsA(isA<AuthFailed>()));
  });

  test('guest signs in anonymously once', () async {
    await gateway.continueAsGuest();
    expect(backend.anonymousCalls, 1);
  });

  test('guest failure maps to AuthFailed', () async {
    backend.anonymousError = Exception('anonymous sign-ins are off');
    expect(gateway.continueAsGuest(), throwsA(isA<AuthFailed>()));
  });

  test(
    'the view model stays quiet on timeout and shows failure on error',
    () async {
      final quiet = LoginViewModel(gateway: gateway);
      await quiet.signInWithGoogle();
      expect(quiet.failed, isFalse);
      expect(quiet.outcome, isNull);

      backend.launchResult = false;
      final failing = LoginViewModel(gateway: gateway);
      await failing.signInWithApple();
      expect(failing.failed, isTrue);
    },
  );
}
