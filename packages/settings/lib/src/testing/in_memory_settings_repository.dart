import '../domain/account_profile.dart';
import '../domain/profile_save_failure.dart';
import '../domain/settings_data.dart';
import '../domain/settings_repository.dart';

/// Composition-root and test fake (module rule). Pre-backend the
/// signed-in fixture is the profile wireframe's customer.
class InMemorySettingsRepository implements SettingsRepository {
  InMemorySettingsRepository({
    this.guest = false,
    this.failActions = false,
    this.notificationsGranted = true,
    bool notificationsEnabled = true,
    String languageCode = 'en',
    String accountName = 'Ahmed Hassan',
    String accountPhone = '+20 100 123 4567',
    this.afterSignOut,
  }) : _name = guest ? null : accountName,
       _phone = guest ? null : accountPhone,
       _data = SettingsData(
         languageCode: languageCode,
         notificationsEnabled: notificationsEnabled,
         accountName: guest ? null : accountName,
         accountContact: guest ? null : accountPhone,
       );

  final bool guest;

  /// Runs the same device cleanup hook as the configured repository.
  final Future<void> Function()? afterSignOut;

  /// Makes every write throw, for the error path.
  bool failActions;

  /// False stands in for a phone that refuses the permission: turning order
  /// updates on then leaves them off.
  bool notificationsGranted;

  /// A code the fake refuses a profile save with, for the editor's error path
  /// (`save_profile:invalid_phone`).
  String? saveFailureCode;

  SettingsData _data;
  String? _name;
  String? _phone;
  int signOutCount = 0;
  int deleteCount = 0;

  void _check() {
    if (failActions) throw StateError('write failed');
  }

  @override
  Future<SettingsData> fetchSettings() async => _data;

  @override
  Future<AccountProfile> fetchProfile() async {
    if (failActions) throw StateError('read failed');
    return AccountProfile(name: _name, phone: _phone);
  }

  @override
  Future<void> saveProfile({
    required String name,
    required String phone,
  }) async {
    _check();
    final code = saveFailureCode;
    if (code != null) throw ProfileSaveFailure(code);
    _name = name;
    _phone = phone;
    _data = _data.copyWith(accountName: name, accountContact: phone);
  }

  @override
  Future<void> setLanguage(String languageCode) async {
    _check();
    _data = _data.copyWith(languageCode: languageCode);
  }

  @override
  Future<bool> setNotificationsEnabled({required bool enabled}) async {
    _check();
    final effective = enabled && notificationsGranted;
    _data = _data.copyWith(notificationsEnabled: effective);
    return effective;
  }

  @override
  Future<void> signOut() async {
    _check();
    await afterSignOut?.call();
    signOutCount++;
  }

  @override
  Future<void> deleteAccount() async {
    _check();
    deleteCount++;
    await afterSignOut?.call();
  }
}
