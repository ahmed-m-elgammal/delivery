import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/settings_data.dart';
import '../domain/settings_repository.dart';

/// Settings on the real backend, on the signed-in session (RLS decides what
/// the customer can read). The language is saved on the profile and on the
/// device, so the app can open in it before the network answers.
class SupabaseSettingsRepository implements SettingsRepository {
  SupabaseSettingsRepository(
    this._client, {
    this.applyNotifications,
    this.afterSignOut,
  });

  /// Uses the client the app already initialized at sign-in.
  factory SupabaseSettingsRepository.initialized({
    Future<void> Function({required bool enabled})? applyNotifications,
    Future<void> Function()? afterSignOut,
  }) => SupabaseSettingsRepository(
    Supabase.instance.client,
    applyNotifications: applyNotifications,
    afterSignOut: afterSignOut,
  );

  /// The device key the app reads at start to pick its language.
  static const languageKey = 'app_language';
  static const _notificationsKey = 'order_updates_enabled';

  final SupabaseClient _client;

  /// Turns this phone's push on or off (the push service owns the token).
  final Future<void> Function({required bool enabled})? applyNotifications;

  /// Runs before the session ends, for example to drop this phone's token.
  final Future<void> Function()? afterSignOut;

  /// The language saved on this device, or null before the first choice.
  static Future<String?> savedLanguage() async =>
      (await SharedPreferences.getInstance()).getString(languageKey);

  @override
  Future<SettingsData> fetchSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final user = _client.auth.currentUser;
    final language = prefs.getString(languageKey) ?? 'ar';
    final notifications = prefs.getBool(_notificationsKey) ?? true;
    if (user == null || user.isAnonymous) {
      return SettingsData(
        languageCode: language,
        notificationsEnabled: notifications,
      );
    }
    final row = await _client
        .from('users')
        .select('display_name, phone, email')
        .eq('id', user.id)
        .maybeSingle();
    final name = (row?['display_name'] as String?)?.trim();
    return SettingsData(
      languageCode: language,
      notificationsEnabled: notifications,
      accountName: name == null || name.isEmpty ? user.email ?? '-' : name,
      accountContact: (row?['phone'] as String?) ?? row?['email'] as String?,
    );
  }

  @override
  Future<void> setLanguage(
    String languageCode, {
    bool bestEffortProfile = false,
  }) async {
    final user = _client.auth.currentUser;
    final userId = user == null || user.isAnonymous ? null : user.id;
    final prefs = await SharedPreferences.getInstance();
    if (bestEffortProfile) {
      // the device preference is what launch reads, so it goes first and the
      // profile's locale is best effort
      await prefs.setString(languageKey, languageCode);
      if (userId != null) unawaited(_saveProfileLocale(userId, languageCode));
      return;
    }
    if (userId != null) {
      await _client
          .from('users')
          .update({'locale': languageCode})
          .eq('id', userId);
    }
    await prefs.setString(languageKey, languageCode);
  }

  Future<void> _saveProfileLocale(String userId, String languageCode) async {
    try {
      await _client
          .from('users')
          .update({'locale': languageCode})
          .eq('id', userId);
    } on Object {
      // best effort: the device preference already holds the choice
    }
  }

  @override
  Future<void> setNotificationsEnabled({required bool enabled}) async {
    await applyNotifications?.call(enabled: enabled);
    await (await SharedPreferences.getInstance()).setBool(
      _notificationsKey,
      enabled,
    );
  }

  @override
  Future<void> signOut() async {
    await afterSignOut?.call();
    await _client.auth.signOut();
  }

  @override
  Future<void> deleteAccount() async {
    await _client.rpc('delete_my_account');
    await signOut();
  }
}
