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
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthCancelled();
      }
      throw const AuthFailed();
    }
  }
}
