import 'account_profile.dart';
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

  /// The customer's own name and phone, read from their own row. Both null for
  /// a guest, who has no profile to edit.
  Future<AccountProfile> fetchProfile();

  /// `save_profile` (0039): the one writer for the name and phone, and the
  /// same function the checkout gate saves through, so both screens share its
  /// validation. Throws a `ProfileSaveFailure` carrying the server's own code
  /// when the backend refuses.
  Future<void> saveProfile({required String name, required String phone});

  Future<void> signOut();

  /// Anonymizes personal fields and keeps order rows for accounting
  /// (schema-v1 section 1, profile wireframe).
  Future<void> deleteAccount();
}
