import 'package:auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// A closed picker and a picker Google refuses must not look the same. The
/// first is the user changing their mind; the second is a build Google does
/// not know, and Android has no browser page to fall back to, so it has to
/// reach the screen as a failure (docs/google-sign-in.md).
void main() {
  test('a closed picker is the only quiet outcome', () {
    expect(googleSignInWasCanceled(GoogleSignInExceptionCode.canceled), isTrue);
  });

  test('every other failure is shown, never swallowed', () {
    for (final code in [
      GoogleSignInExceptionCode.clientConfigurationError,
      GoogleSignInExceptionCode.providerConfigurationError,
      GoogleSignInExceptionCode.unknownError,
      GoogleSignInExceptionCode.interrupted,
      GoogleSignInExceptionCode.uiUnavailable,
      GoogleSignInExceptionCode.userMismatch,
    ]) {
      expect(googleSignInWasCanceled(code), isFalse, reason: code.name);
    }
  });
}
