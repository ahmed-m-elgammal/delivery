import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../domain/auth_exceptions.dart';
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
  SupabaseAuthBackend(this._auth, {this.googleNative, this.providerGate});

  final sb.GoTrueClient _auth;

  /// Native Google sign-in; null falls back to the browser page.
  final GoogleIdTokenSource? googleNative;

  /// Refuses a provider page the project has switched off, so that failure
  /// shows on the login screen instead of looking like a dismissed sheet.
  final ProviderGate? providerGate;

  /// Starts the Supabase client with the public URL and publishable
  /// key (never a service-role key) and returns the real gateway.
  static Future<SupabaseAuthGateway> connect({
    required String url,
    required String publishableKey,
  }) async {
    await sb.Supabase.initialize(url: url, publishableKey: publishableKey);
    const webClientId = AuthConfig.googleWebClientId;
    final native =
        defaultTargetPlatform == TargetPlatform.android &&
            webClientId.isNotEmpty
        ? NativeGoogleIdTokenSource(serverClientId: webClientId)
        : null;
    return SupabaseAuthGateway(
      SupabaseAuthBackend(
        sb.Supabase.instance.client.auth,
        googleNative: native,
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
    } on sb.AuthException {
      throw const AuthFailed();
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
    } on sb.AuthException {
      throw const AuthFailed();
    }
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
