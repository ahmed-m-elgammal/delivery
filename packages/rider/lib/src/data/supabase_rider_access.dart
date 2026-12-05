import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_access.dart';

/// Reads the caller's own rider role row. user_roles is readable by its owner
/// (0017), so the session sees only this account's rows.
class SupabaseRiderAccess implements RiderAccessRepository {
  SupabaseRiderAccess(this._client);

  factory SupabaseRiderAccess.initialized() =>
      SupabaseRiderAccess(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<RiderAccess> check({bool fresh = false}) async {
    final rows = await _client
        .from('user_roles')
        .select('status')
        .eq('role', 'rider')
        .eq('status', 'approved')
        .limit(1);
    return (rows as List).isEmpty ? RiderAccess.notRider : RiderAccess.approved;
  }
}
