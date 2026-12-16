import 'dart:convert';

import 'package:auth/auth.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// A sheet that answers with a credential, or throws.
AuthorizationCredentialAppleID _credential({String? identityToken}) {
  return AuthorizationCredentialAppleID(
    userIdentifier: 'apple-user-1',
    givenName: null,
    familyName: null,
    authorizationCode: 'auth-code',
    email: null,
    identityToken: identityToken ?? 'apple.identity.token',
    state: null,
  );
}

void main() {
  group('the sheet', () {
    test('gives Apple the hash of the nonce and the app the raw one', () async {
      String? seenNonce;
      final identity = await appleIdentityFrom((hashedNonce) async {
        seenNonce = hashedNonce;
        return _credential();
      }, 'raw-nonce-1');

      expect(seenNonce, sha256.convert(utf8.encode('raw-nonce-1')).toString());
      expect(identity.nonce, 'raw-nonce-1');
      expect(identity.idToken, 'apple.identity.token');
    });

    test('a dismissed sheet is a cancellation, not a failure', () async {
      await expectLater(
        appleIdentityFrom(
          (_) async => throw const SignInWithAppleAuthorizationException(
            code: AuthorizationErrorCode.canceled,
            message: 'canceled',
          ),
          'raw-nonce-1',
        ),
        throwsA(isA<AuthCancelled>()),
      );
    });

    test('an authorization error is a failure', () async {
      await expectLater(
        appleIdentityFrom(
          (_) async => throw const SignInWithAppleAuthorizationException(
            code: AuthorizationErrorCode.failed,
            message: 'failed',
          ),
          'raw-nonce-1',
        ),
        throwsA(isA<AuthFailed>()),
      );
    });

    test('a device with no Apple sign-in is a failure', () async {
      await expectLater(
        appleIdentityFrom(
          (_) async => throw const SignInWithAppleNotSupportedException(
            message: 'not supported',
          ),
          'raw-nonce-1',
        ),
        throwsA(isA<AuthFailed>()),
      );
    });

    test('a sheet that returns no token is a failure, never a sign-in',
        () async {
      await expectLater(
        appleIdentityFrom((_) async => _credential(identityToken: ''), 'n'),
        throwsA(isA<AuthFailed>()),
      );
    });
  });

  group('the exchange', () {
    late AppleIdentity identity;
    late List<({String idToken, String nonce})> handedOver;

    setUp(() {
      identity = const AppleIdentity(idToken: 'jwt', nonce: 'raw-nonce-1');
      handedOver = [];
    });

    Future<void> signIn({required String idToken, required String nonce}) async {
      handedOver.add((idToken: idToken, nonce: nonce));
    }

    test('hands the token and the raw nonce to the backend', () async {
      final exchange = AppleIdTokenSignIn(_Source(identity), signIn);
      await exchange.run();
      expect(handedOver, [(idToken: 'jwt', nonce: 'raw-nonce-1')]);
    });

    test('a token the backend refuses is a failure the user can see',
        () async {
      final exchange = AppleIdTokenSignIn(
        _Source(identity),
        ({required String idToken, required String nonce}) async =>
            throw Exception('token verification failed'),
      );
      await expectLater(exchange.run(), throwsA(isA<AuthFailed>()));
    });

    test('a backend that throws after a token is still a failure', () async {
      final exchange = AppleIdTokenSignIn(
        _Source(identity),
        ({required String idToken, required String nonce}) async =>
            throw ArgumentError('no session in the answer'),
      );
      await expectLater(exchange.run(), throwsA(isA<AuthFailed>()));
    });

    test('a dismissed sheet never reaches the backend', () async {
      final exchange = AppleIdTokenSignIn(
        _Source(identity, error: const AuthCancelled()),
        signIn,
      );
      await expectLater(exchange.run(), throwsA(isA<AuthCancelled>()));
      expect(handedOver, isEmpty);
    });

    test('a sheet that failed stays a failure and never signs in', () async {
      final exchange = AppleIdTokenSignIn(
        _Source(identity, error: const AuthFailed()),
        signIn,
      );
      await expectLater(exchange.run(), throwsA(isA<AuthFailed>()));
      expect(handedOver, isEmpty);
    });

    test('an unexpected error from the sheet is a failure', () async {
      final exchange = AppleIdTokenSignIn(
        _Source(identity, error: StateError('platform channel closed')),
        signIn,
      );
      await expectLater(exchange.run(), throwsA(isA<AuthFailed>()));
      expect(handedOver, isEmpty);
    });
  });
}

class _Source implements AppleIdTokenSource {
  _Source(this._identity, {this._error});

  final AppleIdentity _identity;
  final Object? _error;

  @override
  Future<AppleIdentity> identity() async {
    final error = _error;
    if (error != null) throw error;
    return _identity;
  }
}
