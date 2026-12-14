/// The app version printed under the Profile footer links (Ali 123035249).
///
/// Passed in at build time so the number on the screen is the number of the
/// build that shipped: `--dart-define=APP_VERSION=<version>`. Every release
/// lane takes it from the build number in app/pubspec.yaml, so the screen and
/// both stores carry the same version. The default below is that version name,
/// for a local run that does not pass the define.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0');
