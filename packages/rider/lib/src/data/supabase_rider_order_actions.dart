import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_order.dart';
import '../domain/rider_order_actions.dart';

/// Takes the step through rider_order_action (0084), which checks the rider,
/// the assignment and the current step itself.
class SupabaseRiderOrderActions implements RiderOrderActions {
  SupabaseRiderOrderActions(this._client);

  factory SupabaseRiderOrderActions.initialized() =>
      SupabaseRiderOrderActions(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<RiderOrder> advance(String partId, String action) async {
    try {
      final result = await _client.rpc<dynamic>(
        'rider_order_action',
        params: {'p_part_id': partId, 'p_action': action},
      );
      return RiderOrder.fromJson(result as Map<String, dynamic>);
    } on PostgrestException catch (e) {
      if (e.message.contains('rider_order:wrong_step')) {
        throw const WrongStepException();
      }
      if (e.message.contains('rider_order:not_your_order')) {
        throw const NotYourOrderException();
      }
      if (e.message.contains('rider_order:not_a_rider')) {
        throw const NotARiderException();
      }
      rethrow;
    }
  }
}
