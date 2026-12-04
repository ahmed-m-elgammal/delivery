import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../domain/auth_exceptions.dart';
import 'auth_backend.dart';
import 'auth_config.dart';
import 'restored_session.dart';
import 'supabase_auth_gateway.dart';

/// Thin adapter from the Supabase client to [AuthBackend]. Holds no
/// rules; those live in [SupabaseAuthGateway] and are unit tested.
class SupabaseAuthBackend implements AuthBackend {
  SupabaseAuthBackend(this._auth);

  final sb.GoTrueClient _auth;

  /// Starts the Supabase client with the public URL and publishable
  /// key (never a service-role key) and returns the real gateway.
  static Future<SupabaseAuthGateway> connect({
    required String url,
    required String publishableKey,
  }) async {
    await sb.Supabase.initialize(url: url, publishableKey: publishableKey);
    return SupabaseAuthGateway(
      SupabaseAuthBackend(sb.Supabase.instance.client.auth),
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
    try {
      return await _auth.signInWithOAuth(switch (provider) {
        SocialProvider.apple => sb.OAuthProvider.apple,
        SocialProvider.google => sb.OAuthProvider.google,
      }, redirectTo: AuthConfig.redirectUrl);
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
