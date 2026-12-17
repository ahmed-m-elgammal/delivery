import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/address_repository.dart';
import '../domain/saved_address.dart';

/// Saved addresses on the signed-in session: row level security limits every
/// read and write to the customer's own rows. Delete hides the row (the order
/// rows keep their own copy of the address), and the newest remaining address
/// becomes the default when the default was removed.
class SupabaseAddressRepository implements AddressRepository {
  SupabaseAddressRepository(this._client);

  factory SupabaseAddressRepository.initialized() =>
      SupabaseAddressRepository(Supabase.instance.client);

  final SupabaseClient _client;

  String get _uid => _client.auth.currentUser!.id;

  Future<List<Map<String, dynamic>>> _rows() async {
    final rows = await _client
        .from('addresses')
        .select('id, label, line, phone, is_default, lat, lon')
        .filter('deleted_at', 'is', null)
        .order('is_default', ascending: false)
        .order('created_at', ascending: false);
    return (rows as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<List<SavedAddress>> fetch() async => [
    for (final r in await _rows())
      SavedAddress(
        id: r['id'] as String,
        label: r['label'] as String?,
        line: (r['line'] as String?) ?? '',
        phone: r['phone'] as String?,
        isDefault: r['is_default'] as bool? ?? false,
        latitude: (r['lat'] as num?)?.toDouble(),
        longitude: (r['lon'] as num?)?.toDouble(),
      ),
  ];

  @override
  Future<void> setDefault(String id) async {
    await _client
        .from('addresses')
        .update({'is_default': false})
        .eq('user_id', _uid)
        .eq('is_default', true)
        .filter('deleted_at', 'is', null);
    await _client.from('addresses').update({'is_default': true}).eq('id', id);
  }

  @override
  Future<void> delete(String id) async {
    await _client
        .from('addresses')
        .update({
          'deleted_at': DateTime.now().toUtc().toIso8601String(),
          'is_default': false,
        })
        .eq('id', id);
    final left = await _rows();
    if (left.isNotEmpty && !left.any((r) => r['is_default'] == true)) {
      await setDefault(left.first['id'] as String);
    }
  }
}
