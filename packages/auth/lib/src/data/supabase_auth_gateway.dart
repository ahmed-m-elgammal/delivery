import 'dart:async';

import '../domain/auth_exceptions.dart';
import '../domain/auth_gateway.dart';
import 'auth_backend.dart';
import 'auth_config.dart';
import 'restored_session.dart';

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

  /// The session stored from an earlier launch, or null.
  RestoredSession? get restoredSession => _backend.currentSession;

  @override
  Future<void> continueAsGuest() async {
    // any existing session is kept: a guest tap never replaces it
    if (_backend.currentSession != null) return;
    try {
      await _backend.signInAnonymously();
    } on Exception {
      throw const AuthFailed();
    }
  }

  Future<void> _oauth(SocialProvider provider) async {
    // listen before launching so a fast deep link is never missed
    final done = Completer<void>();
    // an error after the wait ended must not surface as unhandled
    done.future.ignore();
    final sub = _backend.signedIn.listen(
      (_) {
        if (!done.isCompleted) done.complete();
      },
      onError: (Object error) {
        if (!done.isCompleted) done.completeError(const AuthFailed());
      },
    );
    try {
      final launched = await _backend.launchOAuth(provider);
      if (!launched) throw const AuthFailed();
      await done.future.timeout(timeout);
    } on TimeoutException {
      // a deep link that landed just after the wait still counts
      if (_backend.currentSession != null) return;
      // Nothing came back for the whole wait. That is not the same as the
      // user closing the sheet: a callback the app never receives looks
      // exactly like this, and staying quiet hid a sign-in that could never
      // work (docs/google-sign-in.md). Say it failed, so the screen offers a
      // retry instead of going still.
      throw const AuthFailed();
    } on AuthFailed {
      rethrow;
    } on AuthCancelled {
      rethrow;
    } on AuthProviderDisabled {
      // a provider the project has switched off is a configuration state, not a
      // failed sign-in: the screen names it, so it must survive this catch-all
      rethrow;
    } on Exception {
      throw const AuthFailed();
    } finally {
      await sub.cancel();
    }
  }
}
