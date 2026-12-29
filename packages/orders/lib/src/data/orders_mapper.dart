import 'package:core/core.dart';

import '../domain/order.dart';
import '../domain/order_estimate.dart';
import '../domain/order_tracking.dart';
import '../domain/orders_data.dart';

/// Pure row-to-model mapping for the orders read (no network), so the
/// repository is unit-testable with plain maps.
abstract final class OrdersMapper {
  /// The Arabic or English side of a `{ar, en}` jsonb name. A side the vendor
  /// never wrote falls back to the other, never to empty.
  static String name(Object? json, String languageCode) {
    if (json is String) return json;
    if (json is! Map) return '';
    final side = json[languageCode];
    if (side is String && side.isNotEmpty) return side;
    final other = json[languageCode == 'ar' ? 'en' : 'ar'];
    return other is String ? other : '';
  }

  /// A part's vendor row as PostgREST sends it. The embed is the whole row,
  /// so the name sits under `name`; reading the row itself as if it were the
  /// name returned '' and every past order and tracking part lost its vendor
  /// name on a live backend (Ali 61983027).
  static String vendorName(Object? row, String languageCode) =>
      name(row is Map ? row['name'] : null, languageCode);

  /// `vendors.auto_confirm` off the embedded vendor row.
  ///
  /// Null when the read cannot say: no embed, a vendor row this user cannot
  /// see, a backend whose schema cache predates the column. The model treats
  /// null as unanswered, which is the cautious side - see
  /// [OrderPartTracking.autoConfirm].
  static bool? _autoConfirm(Object? vendor) {
    if (vendor is! Map) return null;
    final flag = vendor['auto_confirm'];
    return flag is bool ? flag : null;
  }

  /// The flow for one part: that flow's steps in position order.
  static List<OrderStatusStep> flow(
    String flowCode,
    List<Map<String, dynamic>> steps,
  ) => [
    for (final s in steps)
      if (s['flow_code'] == flowCode)
        OrderStatusStep(
          code: s['code'] as String,
          position: (s['position'] as num).toInt(),
          textKey: (s['text_key'] as String?) ?? '',
          kind: switch (s['kind']) {
            'cancel' => OrderStepKind.cancel,
            'reject' => OrderStepKind.reject,
            _ => OrderStepKind.normal,
          },
          isTerminal: s['is_terminal'] as bool? ?? false,
        ),
  ]..sort((a, b) => a.position.compareTo(b.position));

  /// True when the order's derived status is a terminal step of its flow, so
  /// it belongs under past orders and not in the in-flight card.
  static bool isFinished(
    Map<String, dynamic> order,
    List<Map<String, dynamic>> steps,
  ) {
    if (order['cancelled_at'] != null) return true;
    final code = order['derived_status'] as String?;
    for (final s in steps) {
      if (s['code'] == code && (s['is_terminal'] as bool? ?? false)) {
        return true;
      }
    }
    return false;
  }

  /// The orders screen: the newest order still moving on top, the rest below.
  static OrdersData ordersData(
    List<Map<String, dynamic>> orders,
    List<Map<String, dynamic>> steps,
  ) {
    final active = <Map<String, dynamic>>[];
    final past = <Map<String, dynamic>>[];
    for (final order in orders) {
      (isFinished(order, steps) ? past : active).add(order);
    }
    return OrdersData(
      activeOrder: active.isEmpty ? null : activeOrder(active.first, steps),
      pastOrders: [for (final order in past) pastOrder(order)],
    );
  }

  /// The in-flight order card. Status is the code the backend set, so the card
  /// shows exactly what the order is doing.
  static ActiveOrderSummary activeOrder(
    Map<String, dynamic> order, [
    List<Map<String, dynamic>> steps = const [],
  ]) {
    final parts = _parts(order);
    return ActiveOrderSummary(
      displayId: displayId(order),
      statusCode: (order['derived_status'] as String?) ?? 'placed',
      vendorCount: parts.length,
      itemCount: _itemCount(parts),
      payment: PaymentMethod.cashOnDelivery,
      totalPiasters: _piasters(order['total_payable']),
      partsDelivered: (order['parts_delivered'] as num?)?.toInt() ?? 0,
      bagsArriving: _bagsArriving(parts, steps),
    );
  }

  /// The bags this order will ever have arrive. A part on a terminal cancel or
  /// reject step is not one of them, and the same rule is what
  /// `order_parts_delivered` counts on the other side (0162), so the card's
  /// "1 of N" and the server's count agree. Without the steps, the parts count
  /// is the honest answer.
  static int _bagsArriving(
    List<Map<String, dynamic>> parts,
    List<Map<String, dynamic>> steps,
  ) {
    if (steps.isEmpty) return parts.length;
    final gone = <String>{
      for (final s in steps)
        if (s['is_terminal'] == true &&
            (s['kind'] == 'cancel' || s['kind'] == 'reject'))
          '${s['flow_code']}|${s['code']}',
    };
    var count = 0;
    for (final part in parts) {
      if (gone.contains('${part['flow_code']}|${part['status_code']}')) {
        continue;
      }
      count++;
    }
    return count;
  }

  /// One past order row. The title names the first vendor, so the row also
  /// carries how many vendors the order came from: without it a two-vendor
  /// order read as if the first kitchen had cooked and charged all of it. The
  /// total stays the order's own figure (one delivery fee on the order, promos
  /// spread across parts), never a per-vendor slice that would not add up.
  static PastOrderSummary pastOrder(Map<String, dynamic> order) {
    final parts = _parts(order);
    final first = parts.isEmpty ? const <String, dynamic>{} : parts.first;
    final vendor = first['vendors'];
    return PastOrderSummary(
      vendorNameEn: vendorName(vendor, 'en'),
      vendorNameAr: vendorName(vendor, 'ar'),
      date: _date(order['placed_at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      itemCount: _itemCount(parts),
      totalPiasters: _piasters(order['total_payable']),
      vendorCount: parts.length,
      // an order the server has no derived status for has not been delivered:
      // defaulting to 'delivered' turned a missing answer into the best possible
      // one, which is the failure this branch exists to remove
      statusCode: (order['derived_status'] as String?) ?? 'placed',
      cancelReason: _reason(order['cancel_reason']),
      lines: _reorderLines(parts),
    );
  }

  /// The part's refusal decision, from the embedded part_outcomes row (0212).
  /// PostgREST sends an embedded to-one relationship as an object and an empty
  /// one as an empty list, so both shapes are read; anything else is no refusal.
  static OrderPartRefusal? _refusal(Object? raw) {
    final row = raw is List ? (raw.isEmpty ? null : raw.first) : raw;
    if (row is! Map) return null;
    final reason = row['reason_code'] as String?;
    if (reason == null || reason.isEmpty) return null;
    return OrderPartRefusal(
      reasonCode: reason,
      feePiasters: (row['fee_piasters'] as num?)?.toInt() ?? 0,
      foodPiasters: (row['food_piasters'] as num?)?.toInt() ?? 0,
      returnablePiasters: (row['returnable_piasters'] as num?)?.toInt() ?? 0,
      payerFee: row['payer_fee'] as String?,
      payerFood: row['payer_food'] as String?,
      payerReturnable: row['payer_returnable'] as String?,
    );
  }

  /// A free-text field the backend stores as typed - the admin's cancel reason
  /// (`orders.cancel_reason`) or the customer's own note (`orders.note`, 0232) -
  /// or null when none was given. A blank string is nothing, so no screen
  /// prints an empty line.
  static String? _reason(Object? value) {
    if (value is! String) return null;
    final reason = value.trim();
    return reason.isEmpty ? null : reason;
  }

  static List<ReorderLine> _reorderLines(List<Map<String, dynamic>> parts) {
    return [
      for (final part in parts)
        for (final item in (part['order_items'] as List?) ?? const [])
          if (item is Map &&
              part['vendor_id'] is String &&
              item['variant_id'] is String &&
              ((item['quantity'] as num?)?.toInt() ?? 0) > 0)
            ReorderLine(
              vendorId: part['vendor_id'] as String,
              variantId: item['variant_id'] as String,
              quantity: (item['quantity'] as num).toInt(),
              // what the line was bought with, so Order again asks for the
              // same thing instead of the bare variant
              optionIds: [
                for (final option in (item['options'] as List?) ?? const [])
                  if (option is Map && option['id'] is String)
                    option['id'] as String,
              ],
              // what the line cost, so a configured line does not come back at
              // the bare variant's price
              unitPricePiasters: (item['unit_price'] as num?)?.toInt(),
              // a weighed line's amount (0369): without it Order again puts
              // back a weighed item with nothing to price
              orderedGrams: (item['ordered_grams'] as num?)?.toInt(),
            ),
    ];
  }

  /// The tracking screen for one order, with its flow and events from the
  /// config, and the estimate the server rendered for it (`order_estimate`,
  /// 0220). A caller with no estimate in hand leaves [estimate] alone, which is
  /// [OrderEstimate.none]: the screen then draws no line rather than an
  /// invented one.
  static OrderTrackingDetail tracking(
    Map<String, dynamic> order,
    List<Map<String, dynamic>> steps, {
    required int cancelWindowMin,
    String? helpWhatsappNumber,
    OrderEstimate estimate = OrderEstimate.none,
  }) {
    final parts = _parts(order);
    final events = (order['order_events'] as List?) ?? const [];
    return OrderTrackingDetail(
      displayId: displayId(order),
      vendorCount: parts.length,
      itemCount: _itemCount(parts),
      totalPiasters: _piasters(order['total_payable']),
      // the money the door asks for, line by line (0006): the server's own
      // numbers, so the cash card never builds one out of another
      itemsTotalPiasters: _piasters(order['items_total']),
      deliveryFeePiasters: _piasters(order['delivery_fee_total']),
      discountPiasters: _piasters(order['discount_total']),
      paymentMethod: order['payment_method'] as String?,
      // the customer's own note (0232), blank read as none
      note: _reason(order['note']),
      // the slot they chose (0352), null for an order placed for now
      scheduledFor: _date(order['scheduled_for']),
      parts: [
        for (final part in parts)
          OrderPartTracking(
            vendorNameEn: vendorName(part['vendors'], 'en'),
            vendorNameAr: vendorName(part['vendors'], 'ar'),
            itemCount: _itemCount([part]),
            totalPiasters: _piasters(part['items_total']),
            flow: flow((part['flow_code'] as String?) ?? '', steps),
            flowCode: (part['flow_code'] as String?) ?? '',
            refusal: _refusal(part['part_outcomes']),
            acceptedAt: _date(part['accepted_at']),
            cancellableUntil: _date(part['cancellable_until']),
            // the shop's board takes an order by itself: part of the cancel
            // rule, not a detail of the vendor row (0363)
            autoConfirm: _autoConfirm(part['vendors']),
            events: [
              for (final e in events)
                if (e is Map && e['part_id'] == part['id'])
                  if (_date(e['at']) != null)
                    OrderStepEvent(
                      code: (e['status_code'] as String?) ?? '',
                      at: _date(e['at'])!,
                      // who wrote it: the server accepts a part with nothing
                      // to prepare at placement (0119), and that is not the
                      // vendor taking the order (0120)
                      actorRole: (e['actor_role'] as String?) ?? '',
                    ),
            ]..sort((a, b) => a.at.compareTo(b.at)),
          ),
      ],
      cancelWindowMin: cancelWindowMin,
      helpWhatsappNumber: helpWhatsappNumber,
      // the server's own sentences: the screen prints one and never formats
      // the number itself (0220)
      etaEn: estimate.en,
      etaAr: estimate.ar,
    );
  }

  /// The order's own code, the one the shop, the admin console, the rider and
  /// support all print. It is the server's stored number (`orders.order_no`,
  /// 0134) printed the way `order_code()` prints it, never a slice of the id:
  /// the uuid's first block, which this returned until now, is a string no
  /// search matches, so a customer reading it out could not be found - not by
  /// the shop, not by support.
  ///
  /// A row that came back without a number - a backend older than 0134, or a
  /// test fixture - prints the pre-0134 code shape instead, which the admin
  /// code search still matches through `order_code_legacy()` (0134). Empty is
  /// the answer only when the row carries neither.
  static String displayId(Map<String, dynamic> order) {
    final number = order['order_no'];
    if (number is num) return AppNumberFormat.orderCode(number.toInt());
    if (number is String) {
      final parsed = int.tryParse(number);
      if (parsed != null) return AppNumberFormat.orderCode(parsed);
    }
    final id = order['id'];
    return id is String && id.isNotEmpty
        ? AppNumberFormat.legacyOrderCode(id)
        : '';
  }

  static List<Map<String, dynamic>> _parts(Map<String, dynamic> order) {
    final parts = (order['order_parts'] as List?) ?? const [];
    return [
      for (final p in parts)
        if (p is Map<String, dynamic>) p,
    ];
  }

  static int _itemCount(List<Map<String, dynamic>> parts) {
    var count = 0;
    for (final part in parts) {
      final items = (part['order_items'] as List?) ?? const [];
      for (final item in items) {
        if (item is Map) count += (item['quantity'] as num?)?.toInt() ?? 0;
      }
    }
    return count;
  }

  static int _piasters(Object? value) => (value as num?)?.toInt() ?? 0;

  /// A timestamp column as the device's wall clock. The backend sends UTC
  /// instants (`...Z` or `+00:00`), and every order time the customer sees -
  /// the timeline steps, the history rows, the cancel window - comes from
  /// here, so they all agree.
  static DateTime? _date(Object? value) => AppInstant.parse(value);
}
