import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/account_profile.dart';
import '../domain/profile_save_failure.dart';
import '../domain/settings_data.dart';
import '../domain/settings_repository.dart';

/// Settings on the real backend, on the signed-in session (RLS decides what
/// the customer can read). The language is saved on the profile and on the
/// device, so the app can open in it before the network answers.
class SupabaseSettingsRepository implements SettingsRepository {
  SupabaseSettingsRepository(
    this._client, {
    this.applyNotifications,
    this.readNotifications,
    this.afterSignOut,
  });

  /// Uses the client the app already initialized at sign-in.
  factory SupabaseSettingsRepository.initialized({
    Future<bool> Function({required bool enabled})? applyNotifications,
    Future<bool> Function()? readNotifications,
    Future<void> Function()? afterSignOut,
  }) => SupabaseSettingsRepository(
    Supabase.instance.client,
    applyNotifications: applyNotifications,
    readNotifications: readNotifications,
    afterSignOut: afterSignOut,
  );

  /// The device key the app reads at start to pick its language.
  static const languageKey = 'app_language';
  static const _notificationsKey = 'order_updates_enabled';

  final SupabaseClient _client;

  /// Turns this phone's push on or off (the push service owns the token) and
  /// answers with the state it ended in: only a granted permission turns it on.
  final Future<bool> Function({required bool enabled})? applyNotifications;

  /// The phone's actual notification permission, asked on every load. Without
  /// it (a demo build) the stored preference is all there is to show.
  final Future<bool> Function()? readNotifications;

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
    final notifications = await _effectiveNotifications(prefs);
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
  Future<void> setLanguage(String languageCode) async {
    final user = _client.auth.currentUser;
    final userId = user == null || user.isAnonymous ? null : user.id;
    final prefs = await SharedPreferences.getInstance();
    // The device preference goes first, for every caller: it is what launch
    // reads, so the choice survives a failed or slow network write. The
    // profile's locale is best effort behind it. The customer screen used to
    // await the profile first, so an offline tap saved nothing, applied
    // nothing and only raised a snackbar.
    await prefs.setString(languageKey, languageCode);
    if (userId != null) unawaited(_saveProfileLocale(userId, languageCode));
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
  Future<bool> setNotificationsEnabled({required bool enabled}) async {
    final effective =
        await applyNotifications?.call(enabled: enabled) ?? enabled;
    await (await SharedPreferences.getInstance()).setBool(
      _notificationsKey,
      effective,
    );
    return effective;
  }

  /// The switch shows what the phone allows, not what was once asked for: a
  /// customer who never granted the permission (Android 13+ asks nothing until
  /// the app does) sees it off, and the stored value follows so the two never
  /// disagree.
  Future<bool> _effectiveNotifications(SharedPreferences prefs) async {
    final reader = readNotifications;
    if (reader == null) return prefs.getBool(_notificationsKey) ?? false;
    var granted = false;
    try {
      granted = await reader();
    } on Object {
      // a phone that cannot answer is not a phone that pushes
      granted = false;
    }
    await prefs.setBool(_notificationsKey, granted);
    return granted;
  }

  @override
  Future<AccountProfile> fetchProfile() async {
    final user = _client.auth.currentUser;
    if (user == null || user.isAnonymous) return const AccountProfile();
    final row = await _client
        .from('users')
        .select('display_name, phone')
        .eq('id', user.id)
        .maybeSingle();
    return AccountProfile(
      name: _trimmed(row?['display_name']),
      phone: _trimmed(row?['phone']),
    );
  }

  /// An empty column is not a saved value: the editor shows an empty field and
  /// asks for it, which is also what `save_profile` treats as missing.
  static String? _trimmed(Object? value) {
    final text = (value as String?)?.trim();
    return text == null || text.isEmpty ? null : text;
  }

  @override
  Future<void> saveProfile({
    required String name,
    required String phone,
  }) async {
    try {
      await _client.rpc(
        'save_profile',
        params: {'p_name': name, 'p_phone': phone},
      );
    } on PostgrestException catch (error) {
      // the backend's own code, never server prose
      throw ProfileSaveFailure(error.message);
    }
  }

  @override
  Future<void> signOut() async {
    await afterSignOut?.call();
    await _client.auth.signOut();
  }

  /// Deletes the account on the server: the `delete-account` function
  /// anonymizes the profile and then removes the Google or Apple login, so the
  /// person cannot sign in again and the order and ledger rows the business
  /// keeps still have a profile to point at. The phone keeps its session until
  /// that answer arrives, so a failure leaves the customer signed in and the
  /// screen as it was: they can try again instead of being dropped with the
  /// account still alive.
  @override
  Future<void> deleteAccount() async {
    try {
      await _client.functions.invoke('delete-account');
    } on FunctionException catch (error) {
      // A 401 is the one answer that means this session's login is already gone
      // (the phone retrying an answer it never received) or the session has
      // ended. Either way there is no session left to keep; the screen still
      // reports that the delete was not confirmed. A sign-out that cannot reach
      // the auth server must not replace that answer with its own error.
      if (error.status == 401) {
        try {
          await signOut();
        } on Object {
          // the session is unusable either way
        }
      }
      rethrow;
    }
    await signOut();
  }
}
