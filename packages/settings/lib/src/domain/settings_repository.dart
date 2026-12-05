import 'settings_data.dart';

/// How the settings feature reads and writes preferences and the
/// account. The Firebase/Supabase-backed implementation lands with the
/// real wiring; the screen depends only on this interface.
abstract interface class SettingsRepository {
  Future<SettingsData> fetchSettings();

  /// Writes the device preference first and the profile's locale best effort
  /// behind it. The device preference is what the app reads at launch, so a
  /// choice is never lost to a failed network write. One order for every
  /// caller: the customer screen and the rider profile used to differ here.
  Future<void> setLanguage(String languageCode);

  /// Turns this phone's order updates on or off and returns the state it
  /// ended in. A phone whose notification permission is refused stays off,
  /// so the switch shows what the phone does, never the wish.
  Future<bool> setNotificationsEnabled({required bool enabled});

  Future<void> signOut();

  /// Anonymizes personal fields and keeps order rows for accounting
  /// (schema-v1 section 1, profile wireframe).
  Future<void> deleteAccount();
}
