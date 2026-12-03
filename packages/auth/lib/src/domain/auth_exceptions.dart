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
