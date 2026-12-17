import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../domain/auth_exceptions.dart';
import 'auth_config.dart';

/// Where the Google ID token comes from. The real one is the native
/// Android account picker; tests use a fake.
abstract interface class GoogleIdTokenSource {
  /// Opens the native account picker and returns the ID token. Throws
  /// [AuthCancelled] when the user closed it and [AuthFailed] otherwise,
  /// including a cancel that arrived before the picker could be drawn.
  Future<String> idToken();
}

/// What a plugin failure means for the sign-in, given how long the picker had
/// to be on screen.
///
/// A cancellation is the one outcome the login screen stays quiet about, and on
/// 17 Dec 2026 that silence swallowed a hard failure: GMS's
/// UNREGISTERED_ON_API_CONSOLE arrived as a cancellation after 24 seconds, and
/// the old rule - "a cancel is only believed within a second of the picker
/// opening" - read it as the user changing their mind. Timing cannot tell the
/// two apart, so it is no longer the decider.
///
/// The rule now: the platform's own words decide. A message that names a client
/// Google will not accept is a configuration failure whatever code it arrived
/// under; a cancellation with no such message is the user closing the picker.
/// Pure, so the rule is tested without a device
/// (test/google_sign_in_failure_test.dart).
Exception googleSignInFailure(GoogleSignInException e, Duration pickerOpen) {
  final code = e.code.name;
  final detail = e.description ?? '';
  // Google refused the client itself: the app is not registered for this build
  // (a missing Android OAuth client, or a SHA-1 that does not match the signing
  // key). Retrying cannot help; the build has to be fixed. The code alone is not
  // enough - the GMS failure above arrived as `canceled`.
  final refusedClient =
      e.code == GoogleSignInExceptionCode.clientConfigurationError ||
      e.code == GoogleSignInExceptionCode.providerConfigurationError ||
      looksLikeRefusedClient(detail);
  if (refusedClient) {
    return AuthMisconfigured(code: code, detail: detail);
  }
  if (e.code == GoogleSignInExceptionCode.canceled) {
    return const AuthCancelled();
  }
  return AuthFailed(code: code, detail: detail);
}

/// Whether the platform's message says Google refused this app's client.
///
/// Matched on what GMS actually said (17 Dec 2026, on the installed build):
/// "This android application is not registered to use OAuth2.0 ...", status
/// UNREGISTERED_ON_API_CONSOLE, and the classic DEVELOPER_ERROR 10.
bool looksLikeRefusedClient(String detail) {
  final text = detail.toLowerCase();
  return text.contains('unregistered') ||
      text.contains('not registered') ||
      text.contains('api console') ||
      text.contains('developer_error') ||
      text.contains('oauth2.0');
}

/// Native Google sign-in (google_sign_in 7): the system account picker, so
/// no browser page and no Supabase address on screen. Needs the OAuth web
/// client id in [AuthConfig.googleWebClientId].
class NativeGoogleIdTokenSource implements GoogleIdTokenSource {
  NativeGoogleIdTokenSource({required this.serverClientId});

  final String serverClientId;
  Future<void>? _ready;

  @override
  Future<String> idToken() async {
    // counts the picker only, not the one-time initialize: a cancel has to be
    // measured against the moment the picker was asked to appear
    final picker = Stopwatch();
    try {
      // initialize runs once per process
      await (_ready ??= GoogleSignIn.instance.initialize(
        serverClientId: serverClientId,
      ));
      picker.start();
      final account = await GoogleSignIn.instance.authenticate();
      picker.stop();
      final token = account.authentication.idToken;
      if (token == null) throw const AuthFailed();
      return token;
    } on GoogleSignInException catch (e) {
      picker.stop();
      debugPrint('[auth] google sign-in failed: ${e.code.name} - ${e.description}');
      // The device log is the only place the real reason exists: no OAuth
      // client for this package and the certificate the installed app is
      // signed with, a web client from another Cloud project, or no usable
      // account. A cancel is logged too, because Google reports the first of
      // those as one. Android never falls back to a browser page, so this
      // line is what says which it was.
      debugPrint(
        'Google sign-in: ${e.code.name} after ${picker.elapsedMilliseconds}ms '
        '(${e.description})',
      );
      throw googleSignInFailure(e, picker.elapsed);
    }
  }
}
