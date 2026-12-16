/// The user closed the Apple or Google sheet without finishing. The
/// login screen stays quiet: dismissing a sheet is not an error.
class AuthCancelled implements Exception {
  const AuthCancelled();
}

/// The provider or the network failed. The login screen shows a
/// plain-language line and lets the user try again.
class AuthFailed implements Exception {
  const AuthFailed();
}

/// The provider is switched off on the auth server, so no attempt can succeed
/// however the user tries it. The login screen names that rather than showing
/// the generic failure line: it is a configuration state, not a flaky sign-in,
/// and the app must not look broken while someone has yet to switch it on.
class AuthProviderDisabled implements Exception {
  const AuthProviderDisabled();
}
