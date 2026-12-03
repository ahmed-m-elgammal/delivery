import 'package:flutter/foundation.dart';

import '../data/placeholder_auth_gateway.dart';
import '../domain/auth_gateway.dart';

/// How the user chose to continue from the login screen.
enum LoginOutcome { google, guest }

/// Login screen state. The view renders [status] and navigates on
/// [outcome]; no navigation or business logic lives in the view.
class LoginViewModel extends ChangeNotifier {
  LoginViewModel({AuthGateway? gateway})
    : _gateway = gateway ?? const PlaceholderAuthGateway();

  final AuthGateway _gateway;

  bool _loading = false;
  LoginOutcome? _outcome;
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

  /// Set once the user has continued; the view navigates on this.
  LoginOutcome? get outcome => _outcome;

  Future<void> signInWithGoogle() => _run(LoginOutcome.google);

  Future<void> exploreAsGuest() => _run(LoginOutcome.guest);

  Future<void> _run(LoginOutcome outcome) async {
    if (_loading) return;
    _loading = true;
    _emit();
    try {
      outcome == LoginOutcome.google
          ? await _gateway.signInWithGoogle()
          : await _gateway.continueAsGuest();
      _outcome = outcome;
    } finally {
      _loading = false;
      _emit();
    }
  }
}
