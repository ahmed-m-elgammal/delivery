import 'dart:async';

import '../domain/auth_exceptions.dart';
import '../domain/auth_gateway.dart';
import 'auth_backend.dart';
import 'auth_config.dart';

/// Real gateway: Apple and Google through Supabase OAuth, and guests
/// as anonymous Supabase users. Maps every backend problem onto
/// [AuthCancelled] and [AuthFailed], the only two the login screen
/// knows about.
class SupabaseAuthGateway implements AuthGateway {
  SupabaseAuthGateway(this._backend, {this.timeout = AuthConfig.oauthTimeout});

  final AuthBackend _backend;

  /// How long to wait for the browser round trip.
  final Duration timeout;

  @override
  Future<void> signInWithGoogle() => _oauth(SocialProvider.google);

  @override
  Future<void> signInWithApple() => _oauth(SocialProvider.apple);

  @override
  Future<void> continueAsGuest() async {
    try {
      await _backend.signInAnonymously();
    } on Exception {
      throw const AuthFailed();
    }
  }

  Future<void> _oauth(SocialProvider provider) async {
    // listen before launching so a fast deep link is never missed
    final done = Completer<void>();
    final sub = _backend.signedIn.listen((_) {
      if (!done.isCompleted) done.complete();
    });
    try {
      final launched = await _backend.launchOAuth(provider);
      if (!launched) throw const AuthFailed();
      await done.future.timeout(timeout);
    } on TimeoutException {
      // the browser was closed or abandoned: same as a dismissed sheet
      throw const AuthCancelled();
    } on AuthFailed {
      rethrow;
    } on AuthCancelled {
      rethrow;
    } on Exception {
      throw const AuthFailed();
    } finally {
      await sub.cancel();
    }
  }
}
