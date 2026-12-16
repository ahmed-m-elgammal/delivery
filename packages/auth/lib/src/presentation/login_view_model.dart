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
    } on Exception {
      // TODO(0.30): report the error to Sentry once it is wired.
      _failed = true;
    } finally {
      _loading = false;
      _pending = null;
      _emit();
    }
  }
}
