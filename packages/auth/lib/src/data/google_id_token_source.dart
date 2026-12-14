import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../domain/auth_exceptions.dart';
import 'auth_config.dart';

/// Where the Google ID token comes from. The real one is the native
/// Android account picker; tests use a fake.
abstract interface class GoogleIdTokenSource {
  /// Opens the native account picker and returns the ID token. Throws
  /// [AuthCancelled] when the user closes it and [AuthFailed] otherwise.
  Future<String> idToken();
}

/// A closed picker is the only outcome the login screen stays quiet about.
/// Every other failure has to reach the screen, including the one Google
/// answers when it does not know this build: staying silent about that hid a
/// sign-in that could never work (docs/google-sign-in.md). Pure, so the rule
/// is tested without a device (test/google_sign_in_failure_test.dart).
bool googleSignInWasCanceled(GoogleSignInExceptionCode code) =>
    code == GoogleSignInExceptionCode.canceled;

/// Native Google sign-in (google_sign_in 7): the system account picker, so
/// no browser page and no Supabase address on screen. Needs the OAuth web
/// client id in [AuthConfig.googleWebClientId].
class NativeGoogleIdTokenSource implements GoogleIdTokenSource {
  NativeGoogleIdTokenSource({required this.serverClientId});

  final String serverClientId;
  Future<void>? _ready;

  @override
  Future<String> idToken() async {
    try {
      // initialize runs once per process
      await (_ready ??= GoogleSignIn.instance.initialize(
        serverClientId: serverClientId,
      ));
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null) throw const AuthFailed();
      return token;
    } on GoogleSignInException catch (e) {
      // The device log is the only place the real reason exists: no OAuth
      // client for this package and the certificate the installed app is
      // signed with, a web client from another Cloud project, or no usable
      // account. Android never falls back to a browser page, so this line is
      // what says which one it was.
      debugPrint('Google sign-in failed: ${e.code.name} ${e.description}');
      if (googleSignInWasCanceled(e.code)) throw const AuthCancelled();
      throw const AuthFailed();
    }
  }
}
