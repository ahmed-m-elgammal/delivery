import 'restored_session.dart';

/// The two social providers the customer app offers (AGENTS.md rule 6:
/// Google or Apple only). There is deliberately no email value here.
enum SocialProvider { apple, google }

/// The narrow slice of the identity backend the gateway needs. The
/// Supabase adapter implements it; tests use a fake, so the gateway's
/// mapping rules are tested without a network.
abstract interface class AuthBackend {
  /// Opens the provider's sign-in page. Returns false when the page
  /// could not be opened. Completion arrives on [signedIn].
  Future<bool> launchOAuth(SocialProvider provider);

  /// Emits once for every sign-in the backend completes, including
  /// the one that finishes through the deep link after the browser.
  Stream<void> get signedIn;

  /// The session stored from an earlier launch or a just-finished
  /// sign-in, or null when signed out.
  RestoredSession? get currentSession;

  /// Signs in as an anonymous backend user (a guest with a real
  /// user id, so row level security applies to guests too).
  Future<void> signInAnonymously();
}
