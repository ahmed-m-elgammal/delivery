import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../domain/auth_exceptions.dart';
import 'apple_id_token_exchange.dart';
import 'apple_id_token_source.dart';
import 'auth_backend.dart';
import 'auth_config.dart';
import 'google_id_token_source.dart';
import 'provider_availability.dart';
import 'restored_session.dart';
import 'supabase_auth_gateway.dart';

/// Thin adapter from the Supabase client to [AuthBackend]. Holds no
/// rules; those live in [SupabaseAuthGateway] and are unit tested.
///
/// The one exception is [providerGate]: only this adapter knows which path a
/// provider takes (a native picker or a browser page), and only the browser
/// path needs the project's switch read first. The rule itself is
/// [ProviderGate], unit tested on its own.
class SupabaseAuthBackend implements AuthBackend {
  SupabaseAuthBackend(
    this._auth, {
    this.googleNative,
    this.appleNative,
    this.providerGate,
  });

  final sb.GoTrueClient _auth;

  /// Native Google sign-in; null falls back to the browser page.
  final GoogleIdTokenSource? googleNative;

  /// The system Apple sheet and its identity token; null everywhere but iOS
  /// and macOS, where it falls back to the Supabase page.
  final AppleIdTokenSource? appleNative;

  /// Refuses a provider page the project has switched off, so that failure
  /// shows on the login screen instead of looking like a dismissed sheet.
  final ProviderGate? providerGate;

  /// Starts the Supabase client with the public URL and publishable
  /// key (never a service-role key) and returns the real gateway.
  static Future<SupabaseAuthGateway> connect({
    required String url,
    required String publishableKey,
  }) async {
    await sb.Supabase.initialize(
      url: url,
      publishableKey: publishableKey,
      // Every read in the app goes through this client, so the deadline is set
      // once, here. Without it PostgREST has no timeout at all and retries
      // three times (1+2+4 seconds of backoff): a stalled read never returns,
      // and the first frame waits on it.
      postgrestOptions: const sb.PostgrestClientOptions(
        requestTimeout: AppDuration.backendRequest,
        retryCount: 1,
      ),
    );
    const webClientId = AuthConfig.googleWebClientId;
    final native =
        defaultTargetPlatform == TargetPlatform.android &&
            webClientId.isNotEmpty
        ? NativeGoogleIdTokenSource(serverClientId: webClientId)
        : null;
    // Apple's sheet is a system sheet: it exists only on Apple's platforms.
    // kIsWeb is checked first because a browser on an iPhone reports iOS as
    // its platform, and the web build has no AuthenticationServices to call.
    final appleNative =
        !kIsWeb &&
            (defaultTargetPlatform == TargetPlatform.iOS ||
                defaultTargetPlatform == TargetPlatform.macOS)
        ? const NativeAppleIdTokenSource()
        : null;
    return SupabaseAuthGateway(
      SupabaseAuthBackend(
        sb.Supabase.instance.client.auth,
        googleNative: native,
        appleNative: appleNative,
        providerGate: ProviderGate(
          SupabaseProviderAvailability(url: url, publishableKey: publishableKey),
        ),
      ),
    );
  }

  @override
  RestoredSession? get currentSession {
    final user = _auth.currentSession?.user;
    return user == null ? null : RestoredSession(isGuest: user.isAnonymous);
  }

  @override
  Stream<void> get signedIn => _auth.onAuthStateChange.where(
    (state) => state.event == sb.AuthChangeEvent.signedIn,
  );

  @override
  Future<bool> launchOAuth(SocialProvider provider) async {
    final native = googleNative;
    if (provider == SocialProvider.google && native != null) {
      // Android signs in through the picker or not at all: Ali's call on
      // 14 Dec 2026, no browser page on that platform (docs/google-sign-in.md).
      return _signInWithGoogleToken(native);
    }
    final apple = appleNative;
    if (provider == SocialProvider.apple && apple != null) {
      // Apple's own sheet: no page opens, so there is nothing for the browser
      // path's gate to protect, but the server still verifies the token and
      // still refuses a provider that is switched off. It is asked here so the
      // screen can say which provider is missing instead of a sheet that
      // closes and does nothing.
      final appleGate = providerGate;
      if (appleGate != null && !await appleGate.allows(SocialProvider.apple)) {
        throw const AuthProviderDisabled();
      }
      // the sheet and the token exchange happen in the app, so there is no
      // page to open: true means the session already exists
      await _signInWithAppleToken(apple);
      return true;
    }
    // a browser page for a provider the project has switched off would answer
    // 400 in the tab and never come back, so it is refused here instead
    final gate = providerGate;
    if (gate != null) await gate.check(provider);
    try {
      return await _auth.signInWithOAuth(
        switch (provider) {
          SocialProvider.apple => sb.OAuthProvider.apple,
          SocialProvider.google => sb.OAuthProvider.google,
        },
        redirectTo: AuthConfig.redirectUrl,
        // The in-app browser is a Safari view that cannot hand a custom
        // scheme back to the app, so the deep link carrying the code never
        // arrives and the wait ends in silence. The system browser hands it
        // back (docs/google-sign-in.md).
        authScreenLaunchMode: sb.LaunchMode.externalApplication,
      );
    } on sb.AuthException catch (e) {
      debugPrint('[auth] oauth sign-in failed: ${e.code} - ${e.message}');
      throw AuthFailed(code: e.code, detail: e.message);
    }
  }

  Future<bool> _signInWithGoogleToken(GoogleIdTokenSource source) async {
    final token = await source.idToken();
    try {
      await _auth.signInWithIdToken(
        provider: sb.OAuthProvider.google,
        idToken: token,
      );
      return true;
    } on sb.AuthException catch (e) {
      // the server answered and refused: keep what it said
      debugPrint('[auth] google token exchange refused: ${e.code} - ${e.message}');
      throw AuthFailed(code: e.code, detail: e.message);
    } on Exception catch (e) {
      // nothing answered at all: a dropped connection, a DNS failure, a timeout.
      // The next move for the person holding the phone is the network, not the
      // account, so this is its own case.
      debugPrint('[auth] google token exchange did not reach the server: $e');
      throw AuthNetworkFailed(detail: e.toString());
    }
  }

  Future<void> _signInWithAppleToken(AppleIdTokenSource source) {
    return AppleIdTokenSignIn(
      source,
      ({required String idToken, required String nonce}) =>
          _auth.signInWithIdToken(
            provider: sb.OAuthProvider.apple,
            idToken: idToken,
            nonce: nonce,
          ),
    ).run();
  }

  @override
  Future<void> signInAnonymously() async {
    try {
      await _auth.signInAnonymously();
    } on sb.AuthException {
      throw const AuthFailed();
    }
  }
}
