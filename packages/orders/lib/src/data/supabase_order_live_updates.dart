import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/order_live_updates.dart';

/// Realtime on the customer's own order: the order row (header status, ETA)
/// and its status events (the steps the tracking screen draws). Both tables
/// are in the realtime publication (0038) and both are read through RLS, so
/// the customer receives only rows they are already allowed to read.
class SupabaseOrderLiveUpdates implements OrderLiveUpdates {
  SupabaseOrderLiveUpdates(this._client);

  /// Uses the client the app already initialized at sign-in (the same one the
  /// auth, catalog and orders reads use).
  factory SupabaseOrderLiveUpdates.initialized() =>
      SupabaseOrderLiveUpdates(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<OrderLiveSubscription> watch({
    required String orderId,
    required void Function() onChange,
  }) async {
    final channel = _client.channel('order:$orderId');
    channel
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'orders',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'id',
          value: orderId,
        ),
        callback: (_) => onChange(),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'order_events',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'order_id',
          value: orderId,
        ),
        callback: (_) => onChange(),
      );
    // subscribe() returns the channel, not a future
    channel.subscribe();
    return _ChannelSubscription(channel);
  }
}

class _ChannelSubscription implements OrderLiveSubscription {
  _ChannelSubscription(this._channel);

  final RealtimeChannel _channel;
  bool _cancelled = false;

  @override
  Future<void> cancel() async {
    if (_cancelled) return;
    _cancelled = true;
    await _channel.unsubscribe();
  }
}
