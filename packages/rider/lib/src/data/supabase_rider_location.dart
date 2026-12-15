import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_location.dart';
import '../domain/rider_order.dart';

/// Reports the rider's position through `rider_report_location` (0176).
///
/// The function checks the role, the online flag and the fix itself; this class
/// only turns its two refusals into exceptions and everything else into the
/// answer the loop reads.
class SupabaseRiderLocation implements RiderLocationRepository {
  SupabaseRiderLocation(this._client);

  factory SupabaseRiderLocation.initialized() =>
      SupabaseRiderLocation(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<RiderLocationReport> report({
    required double latitude,
    required double longitude,
    double? accuracyM,
    DateTime? takenAt,
  }) async {
    try {
      final result = await _client.rpc<dynamic>(
        'rider_report_location',
        params: {
          'p_lat': latitude,
          'p_lng': longitude,
          'p_accuracy_m': accuracyM,
          // the time the device took the fix, so the server can refuse one
          // that sat in a queue while the phone was asleep
          if (takenAt != null) 'p_fixed_at': takenAt.toUtc().toIso8601String(),
        },
      );
      return RiderLocationReport.fromJson(result as Map<String, dynamic>);
    } on PostgrestException catch (e) {
      throw _refusal(e);
    }
  }

  /// The two refusals that stop the loop for good, mapped once. Anything else
  /// rethrows as the original exception: a new server code must look like a
  /// failure, not like a quiet stop.
  Exception _refusal(PostgrestException e) {
    final m = e.message;
    if (m.contains('rider_order:not_signed_in')) {
      return const NotSignedInException();
    }
    if (m.contains('rider_order:not_a_rider') || m.contains('rider:no_rider_row')) {
      return const NotARiderException();
    }
    return e;
  }
}
