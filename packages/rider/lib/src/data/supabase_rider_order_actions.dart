import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_order.dart';
import '../domain/rider_order_actions.dart';
import '../domain/rider_refusal.dart';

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

  @override
  Future<void> refuse(String partId, String reasonCode) async {
    try {
      // one call: the outcome function validates the part, the actor and the
      // step, records the decision and writes the money (0214). The part ends
      // terminal, so it leaves rider_orders and the list behind reloads.
      await _client.rpc<dynamic>(
        'order_part_outcome',
        params: {
          'p_part_id': partId,
          'p_outcome': 'refused',
          'p_reason_code': reasonCode,
        },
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
    if (e.message.contains('rider_order:not_a_rider')
        || e.message.contains('outcome:not_a_rider')) {
      return const NotARiderException();
    }
    if (e.message.contains('outcome:already_recorded')) {
      return const RefusalAlreadyRecordedException();
    }
    if (e.message.contains('outcome:reason_not_allowed')
        || e.message.contains('outcome:not_admin')) {
      return const RefusalReasonNotAllowedException();
    }
    if (e.message.contains('outcome:wrong_step')
        || e.message.contains('outcome:part_closed')) {
      return const WrongStepException();
    }
    if (e.message.contains('outcome:not_your_order')
        || e.message.contains('outcome:part_held')) {
      return const NotYourOrderException();
    }
    return e;
  }
}
