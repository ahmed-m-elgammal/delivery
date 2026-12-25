import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/device_token_registry.dart';

/// Stores tokens through the two functions that own the write (0027, 0046),
/// on the signed-in session, so a customer can only touch their own rows.
class SupabaseDeviceTokenRegistry implements DeviceTokenRegistry {
  SupabaseDeviceTokenRegistry(this._client, {bool Function()? isCustomer})
    : _isCustomer = isCustomer ?? (() => _customerSession(_client));

  /// Uses the client the app already initialized at sign-in.
  factory SupabaseDeviceTokenRegistry.initialized() =>
      SupabaseDeviceTokenRegistry(Supabase.instance.client);

  final SupabaseClient _client;

  /// Whether the current session belongs to a real customer. A guest is an
  /// anonymous Supabase user (auth/supabase_auth_gateway.dart), and 0039 gives
  /// guests no users row on purpose, so device_tokens' foreign key to users
  /// (0002:51) refuses a guest's token with a 409 that says nothing useful.
  /// Nothing is ever pushed to a guest either: guests browse and cannot order
  /// (rules-v1 section 6).
  final bool Function() _isCustomer;

  @override
  Future<bool> register(String token, String platform, {String? locale}) async {
    if (!_isCustomer()) return false;
    await _client.rpc(
      'register_device_token',
      params: {
        'p_fcm_token': token,
        'p_platform': platform,
        if (locale != null) 'p_locale': locale,
      },
    );
    return true;
  }

  @override
  Future<void> unregister(String token) async {
    await _client.rpc('unregister_device_token', params: {'p_token': token});
  }
}

/// The production answer to "is this a customer session": a signed-in user
/// who is not anonymous. The settings repository reads the session the same
/// way (supabase_settings_repository.dart:61).
bool _customerSession(SupabaseClient client) {
  final user = client.auth.currentUser;
  return user != null && !user.isAnonymous;
}
