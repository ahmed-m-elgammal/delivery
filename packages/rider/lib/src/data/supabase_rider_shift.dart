import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_shift.dart';
import 'rider_refusal_from_error.dart';

/// Reads and writes the rider's shift through 0180's three functions. Each one
/// scopes itself to the caller with `rider_uid()`, so this class passes no
/// account and cannot touch anyone else's day. The refusals are the
/// `rider:<code>` family 0090 started; the mapping lives with the account's.
class SupabaseRiderShift implements RiderShiftRepository {
  SupabaseRiderShift(this._client);

  factory SupabaseRiderShift.initialized() =>
      SupabaseRiderShift(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<RiderShift> load() => _call('rider_shift_summary');

  @override
  Future<RiderShift> start() => _call('rider_start_shift');

  @override
  Future<RiderShift> end() => _call('rider_end_shift');

  /// One call, one payload: the three take no arguments, so a request cannot
  /// name a shift or a rider.
  Future<RiderShift> _call(String function) async {
    try {
      final result = await _client.rpc<dynamic>(function);
      if (result is! Map) {
        throw const FormatException('rider_shift: no payload');
      }
      return RiderShift.fromJson(result.cast<String, dynamic>());
    } on PostgrestException catch (e) {
      throw riderRefusalFromError(e) ?? e;
    }
  }
}
