import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/device_token_registry.dart';

/// Stores tokens through the two functions that own the write (0027, 0046),
/// on the signed-in session, so a customer can only touch their own rows.
class SupabaseDeviceTokenRegistry implements DeviceTokenRegistry {
  SupabaseDeviceTokenRegistry(this._client);

  /// Uses the client the app already initialized at sign-in.
  factory SupabaseDeviceTokenRegistry.initialized() =>
      SupabaseDeviceTokenRegistry(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<void> register(String token, String platform) async {
    await _client.rpc(
      'register_device_token',
      params: {'p_fcm_token': token, 'p_platform': platform},
    );
  }

  @override
  Future<void> unregister(String token) async {
    await _client.rpc('unregister_device_token', params: {'p_token': token});
  }
}
