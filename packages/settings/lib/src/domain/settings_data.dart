/// What the settings screen shows (tasks 1.19). Light-only app: there
/// is no theme preference (Ali 52079461).
class SettingsData {
  const SettingsData({
    required this.languageCode,
    required this.notificationsEnabled,
    this.accountName,
    this.accountContact,
  });

  /// `en` or `ar`.
  final String languageCode;
  final bool notificationsEnabled;

  /// Null for a guest, who has no account to show.
  final String? accountName;
  final String? accountContact;

  bool get isGuest => accountName == null;

  SettingsData copyWith({
    String? languageCode,
    bool? notificationsEnabled,
    String? accountName,
    String? accountContact,
  }) => SettingsData(
    languageCode: languageCode ?? this.languageCode,
    notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    accountName: accountName ?? this.accountName,
    accountContact: accountContact ?? this.accountContact,
  );
}
