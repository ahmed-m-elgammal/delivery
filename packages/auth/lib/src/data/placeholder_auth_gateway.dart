import 'package:core/core.dart';

import '../domain/auth_gateway.dart';

/// Stand-in gateway until Firebase Auth is wired (Flutter backlog).
/// Simulates a short round trip so the loading state is real.
class PlaceholderAuthGateway implements AuthGateway {
  const PlaceholderAuthGateway();

  @override
  Future<void> signInWithGoogle() => Future<void>.delayed(AppDuration.long);

  @override
  Future<void> signInWithApple() => Future<void>.delayed(AppDuration.long);

  @override
  Future<void> continueAsGuest() => Future<void>.delayed(AppDuration.short);
}
