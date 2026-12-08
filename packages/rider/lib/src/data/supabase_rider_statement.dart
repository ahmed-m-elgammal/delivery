import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_statement.dart';

/// Reads the rider's statement through `rider_statement` (0090, redefined in
/// 0103). The function scopes itself to the caller with `rider_uid()`, so this
/// class passes no account and cannot read anyone else's money.
///
/// It is also the only money figure the app may read: `rider_cash_held` is
/// revoked from authenticated and anon at 0097:50-57, so cash in hand is not
/// the app's to fetch. `balance` is, and the two agree only while the entry
/// types on a rider account stay the three 0097 names.
class SupabaseRiderStatement implements RiderStatementRepository {
  SupabaseRiderStatement(this._client);

  factory SupabaseRiderStatement.initialized() =>
      SupabaseRiderStatement(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<RiderStatement> load({int limit = 20, int? before}) async {
    final result = await _client.rpc<dynamic>(
      'rider_statement',
      params: {'p_limit': limit, 'p_before': before},
    );
    return RiderStatement.fromJson((result as Map).cast<String, dynamic>());
  }
}
