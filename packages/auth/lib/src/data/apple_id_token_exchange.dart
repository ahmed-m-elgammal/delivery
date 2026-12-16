import '../domain/auth_exceptions.dart';
import 'apple_id_token_source.dart';

/// Hands an Apple identity token to the backend. The real one is Supabase's
/// signInWithIdToken; tests pass a fake, so the exchange is proven without a
/// network or an Apple account.
typedef AppleTokenSignIn =
    Future<void> Function({required String idToken, required String nonce});

/// The rules of the native Apple sign-in: take the token from the system
/// sheet, hand it over, and turn every problem into one of the two outcomes
/// the login screen knows.
///
/// A token the backend refuses must be visible to the user: it is reported as
/// [AuthFailed] (the "didn't go through" line) and never swallowed, because a
/// silent return to the login screen looks like a dismissal.
class AppleIdTokenSignIn {
  const AppleIdTokenSignIn(this._source, this._signIn);

  final AppleIdTokenSource _source;
  final AppleTokenSignIn _signIn;

  /// Completes when the backend holds a session for this Apple identity.
  Future<void> run() async {
    final AppleIdentity identity;
    try {
      identity = await _source.identity();
    } on AuthCancelled {
      rethrow;
    } on AuthFailed {
      rethrow;
    } on Object {
      // the sheet is a plugin boundary: the screen is promised one of the two
      // outcomes, so anything else it throws is reported as a failure
      throw const AuthFailed();
    }
    try {
      await _signIn(idToken: identity.idToken, nonce: identity.nonce);
    } on Object {
      // a refused token, an expired one, an audience Supabase does not know
      throw const AuthFailed();
    }
  }
}
