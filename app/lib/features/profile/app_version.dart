/// The app version printed under the Profile footer links (Ali 123035249).
///
/// Passed in at build time so the number on the screen is the number of the
/// build that shipped: `--dart-define=APP_VERSION=<version>`. The default is
/// the version in app/pubspec.yaml today; a release build sets it from the
/// same place the store build takes it, so the two cannot drift apart.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.0.1');
