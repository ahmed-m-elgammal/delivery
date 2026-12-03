/// How the auth feature talks to an identity backend. The Firebase
/// Auth implementation lands with the auth wiring backlog item; the
/// login screen depends only on this interface.
abstract interface class AuthGateway {
  /// Starts Google sign-in and completes when it succeeds.
  Future<void> signInWithGoogle();

  /// Continues without an account.
  Future<void> continueAsGuest();
}
