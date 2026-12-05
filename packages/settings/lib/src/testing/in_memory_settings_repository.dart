import '../domain/settings_data.dart';
import '../domain/settings_repository.dart';

/// Composition-root and test fake (module rule). Pre-backend the
/// signed-in fixture is the profile wireframe's customer.
class InMemorySettingsRepository implements SettingsRepository {
  InMemorySettingsRepository({
    this.guest = false,
    this.failActions = false,
    String languageCode = 'en',
  }) : _data = SettingsData(
         languageCode: languageCode,
         notificationsEnabled: true,
         accountName: guest ? null : 'Ahmed Hassan',
         accountContact: guest ? null : '+20 100 123 4567',
       );

  final bool guest;

  /// Makes every write throw, for the error path.
  bool failActions;
  SettingsData _data;
  int signOutCount = 0;
  int deleteCount = 0;

  void _check() {
    if (failActions) throw StateError('write failed');
  }

  @override
  Future<SettingsData> fetchSettings() async => _data;

  @override
  Future<void> setLanguage(
    String languageCode, {
    bool bestEffortProfile = false,
  }) async {
    _check();
    _data = _data.copyWith(languageCode: languageCode);
  }

  @override
  Future<void> setNotificationsEnabled({required bool enabled}) async {
    _check();
    _data = _data.copyWith(notificationsEnabled: enabled);
  }

  @override
  Future<void> signOut() async {
    _check();
    signOutCount++;
  }

  @override
  Future<void> deleteAccount() async {
    _check();
    deleteCount++;
  }
}
