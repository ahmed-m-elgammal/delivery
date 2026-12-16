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

  RestoredSession? session;

  @override
  RestoredSession? get currentSession => session;

  @override
  Stream<void> get signedIn => _controller.stream;

  void failStream() => _controller.addError(Exception('stream broke'));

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

  test(
    'a sign-in that never comes back is a failure, not a dismissal',
    () async {
      // A callback the app never receives looks exactly like this. Staying
      // quiet about it hid a sign-in that could never work.
      expect(gateway.signInWithGoogle(), throwsA(isA<AuthFailed>()));
    },
  );

  test(
    'a picker Google refuses shows the failure line at once',
    () async {
      // Android has no browser page to fall back to, so the picker's refusal
      // is the whole answer: it must not wait out the round trip and then go
      // quiet.
      final slow = SupabaseAuthGateway(
        backend,
        timeout: const Duration(seconds: 30),
      );
      backend.launchError = const AuthFailed();
      final watch = Stopwatch()..start();
      final vm = LoginViewModel(gateway: slow);
      await vm.signInWithGoogle();
      expect(vm.failed, isTrue);
      expect(vm.outcome, isNull);
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    },
  );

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

  test('a native picker that was closed counts as dismissed', () async {
    backend.launchError = const AuthCancelled();
    expect(gateway.signInWithGoogle(), throwsA(isA<AuthCancelled>()));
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
    'the view model shows the failure line when nothing comes back',
    () async {
      final silent = LoginViewModel(gateway: gateway);
      await silent.signInWithGoogle();
      expect(silent.failed, isTrue);
      expect(silent.outcome, isNull);

      backend.launchResult = false;
      final failing = LoginViewModel(gateway: gateway);
      await failing.signInWithApple();
      expect(failing.failed, isTrue);
    },
  );

  test('a closed sheet stays quiet on the view model', () async {
    backend.launchError = const AuthCancelled();
    final vm = LoginViewModel(gateway: gateway);
    await vm.signInWithGoogle();
    expect(vm.failed, isFalse);
    expect(vm.outcome, isNull);
  });

  test(
    'a deep link that stored without an event still signs in at the timeout',
    () async {
      backend.onLaunch = () => Future<void>.delayed(
        const Duration(milliseconds: 20),
        () => backend.session = const RestoredSession(isGuest: false),
      );
      await gateway.signInWithGoogle();
    },
  );

  test('a stream error ends the attempt as a failure at once', () async {
    final slow = SupabaseAuthGateway(
      backend,
      timeout: const Duration(seconds: 5),
    );
    backend.onLaunch = () => Future<void>.microtask(backend.failStream);
    await expectLater(slow.signInWithApple(), throwsA(isA<AuthFailed>()));
  });

  test('an existing session is kept when guest is tapped', () async {
    backend.session = const RestoredSession(isGuest: true);
    await gateway.continueAsGuest();
    expect(backend.anonymousCalls, 0);
  });

  test('a stored session is reported as restored', () {
    expect(gateway.restoredSession, isNull);
    backend.session = const RestoredSession(isGuest: true);
    expect(gateway.restoredSession?.isGuest, isTrue);
  });

  test('the unavailable gateway fails every sign-in', () async {
    const g = UnavailableAuthGateway();
    await expectLater(g.signInWithGoogle(), throwsA(isA<AuthFailed>()));
    await expectLater(g.signInWithApple(), throwsA(isA<AuthFailed>()));
    await expectLater(g.continueAsGuest(), throwsA(isA<AuthFailed>()));
  });

  test('a switched-off provider keeps its own exception through the gateway',
      () async {
    // the screen names a disabled provider, so the gateway must not flatten it
    // into AuthFailed: that catch-all is what made the specific copy
    // unreachable until this test existed
    backend.launchError = const AuthProviderDisabled();
    await expectLater(
      gateway.signInWithApple(),
      throwsA(isA<AuthProviderDisabled>()),
    );
    expect(backend.launched, SocialProvider.apple);
  });

  test(
    'a stream error after a failed launch is not reported as unhandled',
    () async {
      backend.launchError = Exception('boom');
      await expectLater(gateway.signInWithGoogle(), throwsA(isA<AuthFailed>()));
      backend.failStream();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    },
  );
}
