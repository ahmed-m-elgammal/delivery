/// A push as the app reads it: the server sends codes and ids, never words
/// (AGENTS.md rule 2). Two kinds arrive here: a change in an order's status,
/// and the second bag of a mixed cart landing on the rider already carrying
/// the order (0130, 0133).
class PushMessage {
  const PushMessage({
    this.type = orderStatusType,
    this.statusCode,
    this.orderId,
  });

  /// Data keys the send-push function writes. Wire names, never shown.
  static const typeKey = 'type';
  static const orderIdKey = 'order_id';
  static const statusCodeKey = 'status_code';
  static const orderStatusType = 'order_status';

  /// A second bag joined the order the rider already carries. Not a status
  /// change, so it carries no status code, only the order.
  static const riderSecondBagType = 'rider_second_bag';

  final String type;

  /// The step the order moved to. Set on an order status push only.
  final String? statusCode;
  final String? orderId;

  bool get isRiderSecondBag => type == riderSecondBagType;

  /// Null for any push the app does not act on: an unknown type, a status push
  /// with no step, or a second-bag push with no order to open.
  static PushMessage? fromData(Map<String, dynamic> data) {
    final id = data[orderIdKey];
    final orderId = id is String && id.isNotEmpty ? id : null;
    switch (data[typeKey]) {
      case orderStatusType:
        final code = data[statusCodeKey];
        if (code is! String || code.isEmpty) return null;
        return PushMessage(
          type: orderStatusType,
          statusCode: code,
          orderId: orderId,
        );
      case riderSecondBagType:
        // the tap opens the order, so a second bag without one is not usable
        if (orderId == null) return null;
        return PushMessage(type: riderSecondBagType, orderId: orderId);
      default:
        return null;
    }
  }
}
