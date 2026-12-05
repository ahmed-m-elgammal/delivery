import 'settings_data.dart';

/// How the settings feature reads and writes preferences and the
/// account. The Firebase/Supabase-backed implementation lands with the
/// real wiring; the screen depends only on this interface.
abstract interface class SettingsRepository {
  Future<SettingsData> fetchSettings();

  /// [bestEffortProfile] writes the device preference first and does not wait
  /// for, or fail on, the profile's locale. The device preference is what the
  /// app reads at launch. Off keeps the customer screen's order: profile first.
  Future<void> setLanguage(
    String languageCode, {
    bool bestEffortProfile = false,
  });

  /// Turns this phone's order updates on or off and returns the state it
  /// ended in. A phone whose notification permission is refused stays off,
  /// so the switch shows what the phone does, never the wish.
  Future<bool> setNotificationsEnabled({required bool enabled});

  Future<void> signOut();

  /// Anonymizes personal fields and keeps order rows for accounting
  /// (schema-v1 section 1, profile wireframe).
  Future<void> deleteAccount();
}
