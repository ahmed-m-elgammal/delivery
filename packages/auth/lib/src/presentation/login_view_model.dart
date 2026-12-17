import 'package:flutter/foundation.dart';

import '../data/placeholder_auth_gateway.dart';
import '../domain/auth_exceptions.dart';
import '../domain/auth_gateway.dart';

/// How the user chose to continue from the login screen.
enum LoginOutcome { google, apple, guest }

/// Login screen state. The view renders [status] and navigates on
/// [outcome]; no navigation or business logic lives in the view.
class LoginViewModel extends ChangeNotifier {
  LoginViewModel({AuthGateway? gateway})
    : _gateway = gateway ?? const PlaceholderAuthGateway();

  final AuthGateway _gateway;

  bool _loading = false;
  LoginOutcome? _outcome;
  LoginOutcome? _pending;
  bool _failed = false;
  bool _providerDisabled = false;
  bool _misconfigured = false;
  bool _networkFailure = false;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit() {
    // an async sign-in can finish after the view is gone
    if (!_disposed) notifyListeners();
  }

  /// True while a sign-in attempt is in flight.
  bool get loading => _loading;

  /// True after a sign-in failed; cleared on the next attempt. A
  /// dismissed sheet is not a failure.
  bool get failed => _failed;

  /// True when the failure was the provider being switched off on the auth
  /// server. The screen names the provider then: telling someone their
  /// sign-in "didn't go through" when nothing on their side can change it
  /// sends them round the same loop again.
  bool get providerDisabled => _providerDisabled;

  /// True when the failure is the build's own configuration (Google refused the
  /// client: a missing Android OAuth client, or a SHA-1 that does not match the
  /// signing key). Nothing the person holding the phone does can fix it, so the
  /// screen says that rather than "try again".
  bool get misconfigured => _misconfigured;

  /// True when the attempt never reached the auth server. The next move is the
  /// connection, not the account.
  bool get networkFailure => _networkFailure;

  /// The sign-in option currently in flight, so only its button spins.
  LoginOutcome? get pending => _pending;

  /// Set once the user has continued; the view navigates on this.
  LoginOutcome? get outcome => _outcome;

  Future<void> signInWithGoogle() => _run(LoginOutcome.google);

  Future<void> signInWithApple() => _run(LoginOutcome.apple);

  Future<void> exploreAsGuest() => _run(LoginOutcome.guest);

  Future<void> _run(LoginOutcome outcome) async {
    if (_loading) return;
    _loading = true;
    _pending = outcome;
    _failed = false;
    _providerDisabled = false;
    _misconfigured = false;
    _networkFailure = false;
    _emit();
    try {
      await switch (outcome) {
        LoginOutcome.google => _gateway.signInWithGoogle(),
        LoginOutcome.apple => _gateway.signInWithApple(),
        LoginOutcome.guest => _gateway.continueAsGuest(),
      };
      _outcome = outcome;
    } on AuthCancelled {
      // the user closed the sheet: stay on the screen, say nothing
    } on AuthProviderDisabled {
      _failed = true;
      _providerDisabled = true;
    } on AuthMisconfigured {
      // the build is not registered for this sign-in; the code and the detail
      // were logged where they were caught
      _failed = true;
      _misconfigured = true;
    } on AuthNetworkFailed {
      _failed = true;
      _networkFailure = true;
    } on Exception catch (e) {
      // TODO(0.30): report the error to Sentry once it is wired.
      debugPrint('[auth] sign-in failed: $e');
      _failed = true;
    } finally {
      _loading = false;
      _pending = null;
      _emit();
    }
  }
}
