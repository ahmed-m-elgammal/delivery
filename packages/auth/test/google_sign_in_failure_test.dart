import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// A closed picker and a picker that Google refused must not look the same.
/// Google answers a misconfigured Android client as a cancellation, and a
/// cancellation is the one outcome the login screen stays quiet about, so a
/// cancel that arrives before any picker could have been drawn is a failure
/// (docs/google-sign-in.md).
void main() {
  const closed = GoogleSignInException(
    code: GoogleSignInExceptionCode.canceled,
    description: 'user closed the picker',
  );

  test('a cancel after the picker was up is the user changing their mind', () {
    expect(
      googleSignInFailure(closed, const Duration(seconds: 3)),
      isA<AuthCancelled>(),
    );
  });

  test('a cancel that names a refused client is configuration, however long it took', () {
    // the shape that reached us on 17 Dec 2026: GMS refused the client and the
    // platform reported it as a cancellation, 24 seconds after the tap
    const gms = GoogleSignInException(
      code: GoogleSignInExceptionCode.canceled,
      description: 'This android application is not registered to use OAuth2.0, '
          'please confirm the package name and SHA-1 certificate fingerprint '
          'match what you registered in Google Developer Console. '
          'status=UNREGISTERED_ON_API_CONSOLE',
    );
    for (final waited in [
      Duration.zero,
      const Duration(milliseconds: 300),
      const Duration(seconds: 24),
      const Duration(milliseconds: 24625),
    ]) {
      final failure = googleSignInFailure(gms, waited);
      expect(failure, isA<AuthMisconfigured>(), reason: '${waited.inMilliseconds}ms');
      expect((failure as AuthFailed).code, 'canceled');
      expect(failure.detail, contains('UNREGISTERED_ON_API_CONSOLE'));
    }
  });

  test('a cancel with nothing to explain it is the user changing their mind', () {
    // timing is not the decider any more: silence is what a cancel means
    for (final waited in [
      Duration.zero,
      const Duration(milliseconds: 300),
      const Duration(seconds: 3),
      const Duration(seconds: 30),
    ]) {
      expect(
        googleSignInFailure(closed, waited),
        isA<AuthCancelled>(),
        reason: '${waited.inMilliseconds}ms',
      );
    }
  });

  test('every non-cancel code is a failure however long it took', () {
    for (final code in [
      GoogleSignInExceptionCode.clientConfigurationError,
      GoogleSignInExceptionCode.providerConfigurationError,
      GoogleSignInExceptionCode.unknownError,
      GoogleSignInExceptionCode.interrupted,
      GoogleSignInExceptionCode.uiUnavailable,
      GoogleSignInExceptionCode.userMismatch,
    ]) {
      for (final waited in [
        Duration.zero,
        const Duration(seconds: 5),
      ]) {
        expect(
          googleSignInFailure(GoogleSignInException(code: code), waited),
          isA<AuthFailed>(),
          reason: '${code.name} after ${waited.inSeconds}s',
        );
      }
    }
  });

  test('a refused client is named as configuration, and keeps the platform code', () {
    for (final code in [
      GoogleSignInExceptionCode.clientConfigurationError,
      GoogleSignInExceptionCode.providerConfigurationError,
    ]) {
      final failure = googleSignInFailure(
        GoogleSignInException(code: code, description: 'DEVELOPER_ERROR'),
        Duration.zero,
      );
      expect(failure, isA<AuthMisconfigured>(), reason: code.name);
      expect((failure as AuthFailed).code, code.name);
      expect(failure.detail, 'DEVELOPER_ERROR');
    }
  });

  test('any other failure keeps the code and the words instead of dropping them', () {
    final failure = googleSignInFailure(
      const GoogleSignInException(
        code: GoogleSignInExceptionCode.unknownError,
        description: 'boom',
      ),
      Duration.zero,
    );
    expect(failure, isA<AuthFailed>());
    expect(failure, isNot(isA<AuthMisconfigured>()));
    expect((failure as AuthFailed).code, 'unknownError');
    expect(failure.detail, 'boom');
  });
}
