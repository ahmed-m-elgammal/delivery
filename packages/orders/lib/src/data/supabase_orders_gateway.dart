import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/order_placement.dart';
import 'orders_gateway.dart';

/// The only code that talks to Supabase for ordering, on the signed-in
/// session, so RLS decides what the customer can do. No secret key.
class SupabaseOrdersGateway implements OrdersGateway {
  SupabaseOrdersGateway(this._client);

  /// Uses the client the app already initialized at sign-in (the same one the
  /// auth gateway and the catalog read use).
  factory SupabaseOrdersGateway.initialized() =>
      SupabaseOrdersGateway(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<Map<String, dynamic>> profileStatus() async {
    final result = await _client.rpc('profile_status');
    return (result as Map).cast<String, dynamic>();
  }

  @override
  Future<Map<String, dynamic>> saveProfile({
    String? name,
    String? phone,
  }) async {
    try {
      final result = await _client.rpc(
        'save_profile',
        params: {'p_name': name, 'p_phone': phone},
      );
      return (result as Map).cast<String, dynamic>();
    } on PostgrestException catch (error) {
      // the backend's own code, never server prose
      throw OrderFailure(error.message);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> addresses() async {
    final rows = await _client
        .from('addresses')
        // lat and lon are generated from the point (0230), so the address list
        // already carries the point without a second read or a WKB parser
        // the four parts of the door (0156) come back with the rest of the
        // address: a customer who typed floor 3 and flat 12 must be able to
        // read them again and correct them, not only at the moment they typed
        // them
        .select('id, label, line, phone, is_default, lat, lon, '
            'floor, apartment, landmark, note')
        .filter('deleted_at', 'is', null)
        .order('is_default', ascending: false)
        .order('created_at');
    return (rows as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<String> addAddress({
    required String line,
    required String phone,
    double? latitude,
    double? longitude,
    String? label,
    String? floor,
    String? apartment,
    String? landmark,
    String? note,
  }) async {
    try {
      final id = await _client.rpc(
        'add_address',
        params: {
          'p_line': line,
          'p_phone': phone,
          'p_lat': latitude,
          'p_lon': longitude,
          'p_label': (label ?? '').trim().isEmpty ? null : label,
          // 0156: the four parts of the door, sent as typed and trimmed; an
          // empty one goes as null so the server stores one spelling of
          // "not given".
          'p_floor': _orNull(floor),
          'p_apartment': _orNull(apartment),
          'p_landmark': _orNull(landmark),
          'p_note': _orNull(note),
        },
      );
      return id as String;
    } on PostgrestException catch (e) {
      throw _failure(_addAddressCode(e));
    }
  }

  /// Trimmed, or null when there is nothing but spaces.
  static String? _orNull(String? value) {
    final trimmed = (value ?? '').trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  Future<List<dynamic>> scheduleSlots(List<String> vendorIds) async {
    try {
      final rows = await _client.rpc(
        'schedule_slots',
        params: {'p_vendor_ids': vendorIds},
      );
      return (rows as List?) ?? const [];
    } on PostgrestException catch (e) {
      throw _failure(e.message);
    }
  }

  @override
  Future<Map<String, dynamic>> quoteCart({
    required List<Map<String, dynamic>> lines,
    required String fulfilment,
    String? addressId,
  }) async {
    final Object? result;
    try {
      result = await _client.rpc(
        'quote_cart',
        params: {
          // the address the order will go to, so the fee is priced for the one
          // the customer picked and not the default behind their back (0079)
          'p_address_id': addressId,
          'p_lines': lines,
          'p_fulfilment': fulfilment,
        },
      );
    } on PostgrestException catch (e) {
      // 0359 refuses the cart with `quote_cart:<code>`. Without this the cart
      // sees an anonymous failure and can only say the connection broke.
      throw _failure(_quoteCode(e));
    }
    // A body that is not the quote's shape is a refusal, not a price: `{}` used
    // to parse into zeros, which drew EGP 0.00 and enabled Place order on a
    // total no server ever agreed to. A network failure never reaches here, so
    // it keeps its own honest line.
    if (result is! Map) throw const OrderFailure('quote_cart:invalid_body');
    final quote = result.cast<String, dynamic>();
    for (final key in const ['items_total', 'delivery_fee', 'total']) {
      if (quote[key] is! num) {
        throw const OrderFailure('quote_cart:invalid_body');
      }
    }
    return quote;
  }

  /// The quote's own code, or the one PostgREST sends when the session ended.
  ///
  /// `quote_cart` is granted to authenticated only, so a signed-out call is
  /// refused before the function runs and carries no `quote_cart:` code at all:
  /// 42501 is a permission refusal and PGRST301 an expired session.
  static String _quoteCode(PostgrestException error) =>
      error.code == '42501' || error.code == 'PGRST301'
      ? 'quote_cart:not_signed_in'
      : error.message;

  /// `add_address` raises its own code for every rule it checks (0175), so a
  /// check violation reaching here is one of the table's four rules. Only the
  /// line rule is named in the message; the rest are a row the customer cannot
  /// fix by retyping, so they are `blocked` rather than blamed on a field.
  /// The constraint 0086 puts on the address line. The migration owns the
  /// name and a test pins the two together; anything else is a rule the
  /// customer cannot fix by retyping, so it is `blocked` rather than blamed on
  /// a field. A loose match would name the wrong field on a lookalike name.
  static const lineConstraint = 'addresses_line_is_an_address';

  static String _addAddressCode(PostgrestException error) {
    if (error.code != '23514') return error.message;
    return error.message.contains(lineConstraint)
        ? 'add_address:invalid_line'
        : 'add_address:blocked';
  }

  @override
  Future<String> placeOrder({
    required String? addressId,
    required List<Map<String, dynamic>> lines,
    String? promoCode,
    Fulfilment fulfilment = Fulfilment.delivery,
    String? idempotencyKey,
    String? note,
    DateTime? scheduledFor,
    int? expectedTotalPiasters,
  }) async {
    try {
      final id = await _client.rpc(
        'place_order',
        params: {
          'p_address_id': addressId,
          'p_lines': lines,
          'p_promo_code': (promoCode ?? '').trim().isEmpty ? null : promoCode,
          'p_fulfilment': fulfilment.wire,
          // one key per checkout attempt (0108): the server answers a retry
          // with the order it already placed
          'p_idempotency_key': idempotencyKey,
          // the customer's words for the whole order (0232), never a line's
          'p_note': (note ?? '').trim().isEmpty ? null : note,
          // the slot they chose (0345); null is an order for now, and the
          // server keeps the floor and writes the release clock
          'p_scheduled_for': scheduledFor?.toUtc().toIso8601String(),
          // the total the customer was shown (0366). The server compares it
          // with its own and refuses rather than charging a number nobody
          // agreed to; null is an old build, which keeps working
          'p_expected_total': expectedTotalPiasters,
        },
      );
      return id as String;
    } on PostgrestException catch (e) {
      throw _failure(e.message, detail: e.details);
    }
  }

  @override
  Future<void> cancelOrder({
    required String orderId,
    String reason = '',
  }) async {
    try {
      await _client.rpc(
        'cancel_order',
        params: {
          'p_order_id': orderId,
          'p_reason': reason.trim().isEmpty ? null : reason.trim(),
        },
      );
    } on PostgrestException catch (e) {
      throw _failure(e.message);
    }
  }

  /// One order with its parts, item lines, vendor names and, for a single
  /// order read, its status events.
  ///
  /// `order_no` is the order's own number (0134). It is selected here because
  /// it is the number every other side prints, through `order_code()`; a read
  /// without it left the app printing a slice of the id that no search matches.
  /// `order_code` itself is a function, not a column, so the code is printed
  /// from the number (AppNumberFormat.orderCode).
  static const _orderColumns =
      'id, order_no, derived_status, parts_delivered, placed_at, items_total, '
      'delivery_fee_total, discount_total, '
      // the customer's own note for the order (0232): read here so the
      // tracking screen can say back what the kitchen and the rider were told
      'total_payable, payment_method, cancelled_at, cancel_reason, note, '
      // the slot a scheduled order is for (0352); null for an order for now
      'scheduled_for, '
      'order_parts(id, vendor_id, flow_code, status_code, items_total, '
      // auto_confirm is the cancel rule's third arm (0363): the app cannot
      // mirror what the read does not carry
      'prep_time_min, accepted_at, cancellable_until, '
      'vendors(name, auto_confirm), '
      // ordered_grams is the weighed line's amount (0369): the read carries it
      // so a past weighed line comes back weighed and the screen can say 500 g
      'order_items(variant_id, quantity, unit_price, line_total, ordered_grams, '
      'options), '
      // the decision, not the status: a refused part is read from the row that
      // says why and who paid (0212), and the customer policy on that table
      // admits the order's own customer
      'part_outcomes(reason_code, fee_piasters, food_piasters, '
      'returnable_piasters, payer_fee, payer_food, payer_returnable))';

  @override
  Future<List<Map<String, dynamic>>> orders({int limit = 20}) async {
    final rows = await _client
        .from('orders')
        .select(_orderColumns)
        .order('placed_at', ascending: false)
        // the parts come back in a promised order, not in whatever order the
        // server happened to build them (0217's headline names one bag)
        .order('accepted_at', ascending: true, referencedTable: 'order_parts')
        .order('id', ascending: true, referencedTable: 'order_parts')
        .limit(limit);
    return (rows as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<Map<String, dynamic>?> order(String orderId) async {
    final row = await _client
        .from('orders')
        .select(
          '$_orderColumns, order_events(status_code, part_id, at, actor_role)',
        )
        .eq('id', orderId)
        .order('accepted_at', ascending: true, referencedTable: 'order_parts')
        .order('id', ascending: true, referencedTable: 'order_parts')
        .maybeSingle();
    return row;
  }

  @override
  Future<List<Map<String, dynamic>>> statusSteps() async {
    final rows = await _client
        .from('status_steps')
        .select('flow_code, code, position, text_key, kind, is_terminal')
        .order('position');
    return (rows as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<Map<String, dynamic>> orderEstimate(String orderId) async {
    final result = await _client.rpc(
      'order_estimate',
      params: {'p_order_id': orderId},
    );
    return (result as Map).cast<String, dynamic>();
  }

  @override
  Future<Map<String, dynamic>> publicSettings(List<String> keys) async {
    if (keys.isEmpty) return const {};
    final rows = await _client
        .from('settings')
        .select('key, value')
        .inFilter('key', keys);
    return {
      for (final row in (rows as List).cast<Map<String, dynamic>>())
        row['key'] as String: row['value'],
    };
  }

  /// The server answers with `<function>:<code>` (0035, 0036) and the app maps
  /// the code to a localized line. Anything else keeps the raw message so it
  /// is not silently swallowed as a known code.
  ///
  /// [detail] is the number `place_order` carries back with a moved total
  /// (0366): the server's own total, in piasters, so the screen can name it.
  Exception _failure(String message, {Object? detail}) {
    final code = message.trim();
    if (code == OrderFailure.totalMoved) {
      final total = int.tryParse('${detail ?? ''}'.trim());
      return OrderFailure(code, serverTotalPiasters: total);
    }
    return OrderFailure(code);
  }
}
