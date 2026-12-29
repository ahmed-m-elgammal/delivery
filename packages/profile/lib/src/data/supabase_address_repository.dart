import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/address_repository.dart';
import '../domain/address_write_failure.dart';
import '../domain/saved_address.dart';

/// Saved addresses on the signed-in session: row level security limits every
/// read and write to the customer's own rows. Delete hides the row (the order
/// rows keep their own copy of the address), and the newest remaining address
/// becomes the default when the default was removed.
///
/// A write that fails comes back as an [AddressWriteFailure] with the cause the
/// screen can say, instead of a raw exception every screen answers the same way.
class SupabaseAddressRepository implements AddressRepository {
  SupabaseAddressRepository(this._client);

  factory SupabaseAddressRepository.initialized() =>
      SupabaseAddressRepository(Supabase.instance.client);

  final SupabaseClient _client;

  String get _uid {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AddressWriteFailure(AddressWriteFailure.notSignedIn);
    }
    return user.id;
  }

  Future<List<Map<String, dynamic>>> _rows() async {
    final rows = await _client
        .from('addresses')
        // the four parts of the door (0156) come with the rest: the home
        // header's picker draws the same card as the checkout, so it has to
        // hold the same address
        .select('id, label, line, phone, is_default, lat, lon, '
            'floor, apartment, landmark, note')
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
        floor: _orNull(r['floor'] as String?),
        apartment: _orNull(r['apartment'] as String?),
        landmark: _orNull(r['landmark'] as String?),
        note: _orNull(r['note'] as String?),
      ),
  ];

  /// Trimmed, or null when there is nothing but spaces: an address saved before
  /// 0156 and one saved with the boxes left blank read the same way.
  static String? _orNull(String? value) {
    final trimmed = (value ?? '').trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  Future<void> setDefault(String id) => _guarded(() => _setDefault(id));

  Future<void> _setDefault(String id) async {
    await _client
        .from('addresses')
        .update({'is_default': false})
        .eq('user_id', _uid)
        .eq('is_default', true)
        .filter('deleted_at', 'is', null);
    await _client.from('addresses').update({'is_default': true}).eq('id', id);
  }

  @override
  Future<void> delete(String id) => _guarded(() async {
    await _client
        .from('addresses')
        .update({
          'deleted_at': DateTime.now().toUtc().toIso8601String(),
          'is_default': false,
        })
        .eq('id', id);
    final left = await _rows();
    if (left.isEmpty || left.any((r) => r['is_default'] == true)) return;
    try {
      // the guarded writer, so a refusal arrives as an AddressWriteFailure and
      // this catch can see it: calling the raw one let a PostgrestException
      // past here, out to the outer guard, and the customer read "blocked"
      // over a list that still held the row they had deleted
      await setDefault(left.first['id'] as String);
    } on AddressWriteFailure catch (failure) {
      // the row is already gone; only the new default is missing, and which
      // half failed decides what the customer can do about it
      throw AddressWriteFailure(
        failure.code == AddressWriteFailure.notSignedIn
            ? AddressWriteFailure.deleteSignedOut
            : AddressWriteFailure.defaultAfterDelete,
      );
    }
  });

  /// Runs one write and turns whatever it threw into the cause the screen says.
  ///
  /// 23505 is the one-default index losing a race with another phone, 23514 is a
  /// row the line rule (0086) will not let the database update, and a missing
  /// session or a permission refusal is the customer having to sign in again.
  Future<void> _guarded(Future<void> Function() write) async {
    try {
      await write();
    } on AddressWriteFailure {
      rethrow;
    } on PostgrestException catch (error) {
      throw AddressWriteFailure(switch (error.code) {
        '23505' => AddressWriteFailure.conflict,
        '23514' => AddressWriteFailure.blocked,
        '42501' || 'PGRST301' => AddressWriteFailure.notSignedIn,
        _ => AddressWriteFailure.failed,
      });
    } on Object {
      throw const AddressWriteFailure(AddressWriteFailure.failed);
    }
  }
}
