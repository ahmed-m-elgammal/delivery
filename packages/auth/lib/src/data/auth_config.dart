import 'package:core/core.dart';

/// Constants for the Supabase sign-in. Not user-visible text.
abstract final class AuthConfig {
  /// Deep link the provider page returns to. Uses the Android
  /// application id from AGENTS.md; the same value must be on the
  /// Supabase redirect allow list, in AndroidManifest.xml and in
  /// Info.plist (a test checks the three agree).
  static const String redirectUrl = 'com.jaylak.mobile://login-callback/';

  /// How long the gateway waits for the browser round trip before it
  /// treats the attempt as dismissed.
  static const Duration oauthTimeout = AppDuration.signInWait;
}
