/// The user closed the Apple or Google sheet without finishing. The
/// login screen stays quiet: dismissing a sheet is not an error.
class AuthCancelled implements Exception {
  const AuthCancelled();
}

/// The provider or the network failed. The login screen shows a
/// plain-language line and lets the user try again.
///
/// [code] and [detail] are carried rather than discarded: the platform's own
/// words for what went wrong are the only thing that can name a failure that
/// only happens on a real device (docs/google-sign-in.md). They are logged, not
/// shown - the screen's line is chosen by the exception type.
class AuthFailed implements Exception {
  const AuthFailed({this.code, this.detail});

  final String? code;
  final String? detail;
}

/// The build or the platform is not set up for this sign-in, so no attempt can
/// succeed: Google answered a client the app is not registered for, which on
/// Android is a missing or mismatched OAuth client (DEVELOPER_ERROR, 12500).
/// The screen says so instead of "try again", which would send the person
/// holding the phone round the same loop.
class AuthMisconfigured extends AuthFailed {
  const AuthMisconfigured({super.code, super.detail});
}

/// The token exchange never reached the auth server: the network dropped or the
/// request failed before any answer came back. Distinct from a provider refusal
/// because the next move is different - check the connection, not the account.
class AuthNetworkFailed extends AuthFailed {
  const AuthNetworkFailed({super.code, super.detail});
}

/// The provider is switched off on the auth server, so no attempt can succeed
/// however the user tries it. The login screen names that rather than showing
/// the generic failure line: it is a configuration state, not a flaky sign-in,
/// and the app must not look broken while someone has yet to switch it on.
class AuthProviderDisabled implements Exception {
  const AuthProviderDisabled();
}
