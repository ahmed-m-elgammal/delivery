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

  test('a cancel that arrives before a picker could be drawn is a failure', () {
    // this is the shape a wrong fingerprint or a missing Android client takes
    for (final waited in [
      Duration.zero,
      const Duration(milliseconds: 40),
      const Duration(milliseconds: 300),
    ]) {
      expect(
        googleSignInFailure(closed, waited),
        isA<AuthFailed>(),
        reason: '${waited.inMilliseconds}ms',
      );
    }
  });

  test('the floor itself is the boundary, and it is a real second', () {
    const floor = AppDuration.googlePickerCancelFloor;
    expect(floor, const Duration(seconds: 1));
    expect(googleSignInFailure(closed, floor), isA<AuthCancelled>());
    expect(
      googleSignInFailure(
        closed,
        floor - const Duration(milliseconds: 1),
      ),
      isA<AuthFailed>(),
    );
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
