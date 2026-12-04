import '../domain/auth_exceptions.dart';
import '../domain/auth_gateway.dart';

/// Used when a configured build could not reach its backend at
/// startup. Every sign-in fails honestly, so the login screen shows
/// its normal failure line instead of pretending to work.
class UnavailableAuthGateway implements AuthGateway {
  const UnavailableAuthGateway();

  @override
  Future<void> signInWithGoogle() => Future<void>.error(const AuthFailed());

  @override
  Future<void> signInWithApple() => Future<void>.error(const AuthFailed());

  @override
  Future<void> continueAsGuest() => Future<void>.error(const AuthFailed());
}
