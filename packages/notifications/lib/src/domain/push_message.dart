/// An order status push as the app reads it: the server sends codes and ids,
/// never words (AGENTS.md rule 2).
class PushMessage {
  const PushMessage({required this.statusCode, this.orderId});

  /// Data keys the send-push function writes. Wire names, never shown.
  static const typeKey = 'type';
  static const orderIdKey = 'order_id';
  static const statusCodeKey = 'status_code';
  static const orderStatusType = 'order_status';

  final String statusCode;
  final String? orderId;

  /// Null for any push that is not an order status push.
  static PushMessage? fromData(Map<String, dynamic> data) {
    if (data[typeKey] != orderStatusType) return null;
    final code = data[statusCodeKey];
    if (code is! String || code.isEmpty) return null;
    final id = data[orderIdKey];
    return PushMessage(
      statusCode: code,
      orderId: id is String && id.isNotEmpty ? id : null,
    );
  }
}
