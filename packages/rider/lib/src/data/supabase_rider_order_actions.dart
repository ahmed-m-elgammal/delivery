import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_order.dart';
import '../domain/rider_order_actions.dart';

/// Takes the step through rider_order_action (0084), which checks the rider,
/// the assignment and the current step itself, and hands an order back through
/// rider_drop_order (0155), which checks the same things plus the pickup line.
///
/// The drop sends no reason. What a rider would choose from is Ali's vocabulary
/// to name, so the app asks nothing rather than inventing it; the RPC takes an
/// optional one, and the audit row carries it when a caller has one.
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
      throw _refusal(e);
    }
  }

  @override
  Future<void> drop(String partId) async {
    try {
      await _client.rpc<dynamic>(
        'rider_drop_order',
        params: {'p_part_id': partId},
      );
    } on PostgrestException catch (e) {
      throw _refusal(e);
    }
  }

  /// The server's code, in the order the server raises them. A code this build
  /// does not know is rethrown, so the screen says the step failed rather than
  /// naming a rule it has not heard of.
  Exception _refusal(PostgrestException e) {
    if (e.message.contains('rider_order:wrong_step')) {
      return const WrongStepException();
    }
    if (e.message.contains('rider_order:after_pickup')) {
      return const AfterPickupException();
    }
    if (e.message.contains('rider_order:not_your_order')) {
      return const NotYourOrderException();
    }
    if (e.message.contains('rider_order:not_a_rider')) {
      return const NotARiderException();
    }
    return e;
  }
}
