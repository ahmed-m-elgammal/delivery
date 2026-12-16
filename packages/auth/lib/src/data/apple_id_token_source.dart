import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../domain/auth_exceptions.dart';

/// An Apple identity token and the raw nonce it was minted for. Apple only
/// ever sees the nonce's SHA-256; the backend verifies the token against the
/// raw value, so both travel together.
class AppleIdentity {
  const AppleIdentity({required this.idToken, required this.nonce});

  /// The JWT Apple signs for this app (its `aud` is the bundle id).
  final String idToken;

  /// The unhashed nonce, the one the backend checks the token against.
  final String nonce;
}

/// Where the Apple identity token comes from. The real one is the system
/// authorization sheet; tests use a fake.
abstract interface class AppleIdTokenSource {
  /// Shows the sheet and returns the token. Throws [AuthCancelled] when the
  /// user dismisses it and [AuthFailed] for anything else.
  Future<AppleIdentity> identity();
}

/// The system Sign in with Apple sheet (AuthenticationServices on iOS and
/// macOS): Apple's own UI over our app, no browser page and no Supabase
/// address on screen. iOS needs the Sign in with Apple capability on the app
/// id and `com.apple.developer.applesignin` in the entitlements file; without
/// them the sheet never opens and this reports a failure.
class NativeAppleIdTokenSource implements AppleIdTokenSource {
  const NativeAppleIdTokenSource();

  @override
  Future<AppleIdentity> identity() {
    // a fresh nonce per attempt, so a captured token cannot be replayed
    return appleIdentityFrom(_sheet, generateNonce());
  }

  Future<AuthorizationCredentialAppleID> _sheet(String hashedNonce) {
    return SignInWithApple.getAppleIDCredential(
      scopes: const [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
      nonce: hashedNonce,
    );
  }
}

/// The rules around the sheet, with the sheet itself passed in so they are
/// proven without the plugin: Apple is handed the SHA-256 of [rawNonce] and
/// the backend gets [rawNonce] back. A dismissed sheet is [AuthCancelled]
/// (silent on the login screen); everything else, including a sheet that came
/// back without a token, is [AuthFailed] so the user sees the failure line
/// instead of a screen that looks like nothing happened.
Future<AppleIdentity> appleIdentityFrom(
  Future<AuthorizationCredentialAppleID> Function(String hashedNonce) sheet,
  String rawNonce,
) async {
  final hashed = sha256.convert(utf8.encode(rawNonce)).toString();
  try {
    final credential = await sheet(hashed);
    final token = credential.identityToken;
    if (token == null || token.isEmpty) throw const AuthFailed();
    return AppleIdentity(idToken: token, nonce: rawNonce);
  } on SignInWithAppleAuthorizationException catch (error) {
    if (error.code == AuthorizationErrorCode.canceled) {
      throw const AuthCancelled();
    }
    throw const AuthFailed();
  } on SignInWithAppleException {
    // not supported here, no Apple ID on the device, a broken credential
    throw const AuthFailed();
  }
}
