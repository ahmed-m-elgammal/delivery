import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_access.dart';
import 'prefs_rider_access_store.dart';
import 'supabase_rider_access.dart';

/// Answers from what this device remembers for the signed-in account, so a
/// customer's launch never waits on the rider role. A `fresh` check asks the
/// backend and updates the memory; the role gate makes one at launch behind a
/// remembered answer, and again when the app returns to the foreground.
///
/// A remembered answer can be old for a moment. A customer just approved as a
/// rider opens the customer home, and the gate's background check moves them
/// to the rider home. A rider whose role was revoked opens an empty rider home,
/// and every rider function refuses them on the server (0084).
class CachedRiderAccess implements RiderAccessRepository {
  CachedRiderAccess({
    required this._source,
    required this._store,
    required this._userId,
  });

  /// The live backend, the device memory and the signed-in account.
  factory CachedRiderAccess.initialized() => CachedRiderAccess(
    source: SupabaseRiderAccess.initialized(),
    store: PrefsRiderAccessStore(),
    userId: () => Supabase.instance.client.auth.currentUser?.id,
  );

  final RiderAccessRepository _source;
  final RiderAccessStore _store;
  final String? Function() _userId;

  @override
  Future<RiderAccess> check({bool fresh = false}) async {
    final user = _userId();
    if (user == null) return _source.check(fresh: true);
    final known = fresh ? null : await _remembered(user);
    if (known != null) return known;
    final access = await _source.check(fresh: true);
    await _remember(user, access);
    return access;
  }

  Future<RiderAccess?> _remembered(String user) async {
    try {
      return await _store.read(user);
    } on Object {
      return null;
    }
  }

  Future<void> _remember(String user, RiderAccess access) async {
    try {
      await _store.write(user, access);
    } on Object {
      // the memory is an optimization; a failed write only costs a read
    }
  }
}
