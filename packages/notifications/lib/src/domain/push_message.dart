/// A push as the app reads it: the server sends codes and ids, never words
/// (AGENTS.md rule 2). Two kinds arrive here: a change in an order's status,
/// and the second bag of a mixed cart landing on the rider already carrying
/// the order (0130, 0133).
class PushMessage {
  const PushMessage({
    this.type = orderStatusType,
    this.statusCode,
    this.orderId,
    this.partId,
    this.title,
    this.body,
  });

  /// Data keys the send-push function writes. Wire names, never shown.
  static const typeKey = 'type';
  static const orderIdKey = 'order_id';
  static const partIdKey = 'part_id';
  static const statusCodeKey = 'status_code';
  static const orderStatusType = 'order_status';

  /// A second bag joined the order the rider already carries. Not a status
  /// change, so it carries no status code, only the order.
  static const riderSecondBagType = 'rider_second_bag';

  /// An order has been assigned to the rider, the first of the two steps he is
  /// pushed for (0149).
  static const riderAssignedType = 'rider_assigned';

  /// The bag he is carrying is packed and waiting, the second of the two steps
  /// (0149).
  static const riderReadyType = 'rider_ready';

  /// An announcement an admin wrote, in the language this phone reads. It is
  /// not about an order, so it carries no order id, and its words arrive with
  /// it: the server stores both languages and sends the one this phone reads.
  static const announcementType = 'announcement';

  /// An order is waiting in the pool and he is free to take it. He does not
  /// own it yet, so a tap opens the pool card, not one of his own cards.
  static const riderPoolType = 'rider_pool';

  /// The bag on his name is on hold: it is hidden from him and cannot move until
  /// an admin releases it, so he is told not to ride for it (0314).
  static const riderHeldType = 'rider_held';

  final String type;

  /// The step the order moved to. Set on an order status push only.
  final String? statusCode;
  final String? orderId;

  /// The words an announcement carries, already in this phone's language.
  final String? title;
  final String? body;

  /// The bag the push is about: a rider's card is one part, so this is what
  /// names the card a tap should open.
  final String? partId;

  bool get isRiderSecondBag => type == riderSecondBagType;
  bool get isRiderAssigned => type == riderAssignedType;
  bool get isRiderReady => type == riderReadyType;
  bool get isRiderHeld => type == riderHeldType;
  bool get isRiderPool => type == riderPoolType;
  bool get isAnnouncement => type == announcementType;

  /// The three pushes about a rider's own order (0133, 0149). A tap on one
  /// belongs on the rider side and on that order, whatever side the app was
  /// showing when it arrived. A held bag is not one of them: the rider side
  /// hides a held part, so a tap would open nothing (0314).
  bool get opensRiderOrder =>
      isRiderSecondBag || isRiderAssigned || isRiderReady;

  /// Null for any push the app does not act on: an unknown type, a status push
  /// with no step, or a second-bag push with no order to open.
  static PushMessage? fromData(Map<String, dynamic> data) {
    final id = data[orderIdKey];
    final orderId = id is String && id.isNotEmpty ? id : null;
    final part = data[partIdKey];
    final partId = part is String && part.isNotEmpty ? part : null;
    switch (data[typeKey]) {
      case orderStatusType:
        final code = data[statusCodeKey];
        if (code is! String || code.isEmpty) return null;
        return PushMessage(
          type: orderStatusType,
          statusCode: code,
          orderId: orderId,
          partId: partId,
        );
      case riderSecondBagType:
        // the tap opens the order, so a second bag without one is not usable
        if (orderId == null) return null;
        return PushMessage(
          type: riderSecondBagType,
          orderId: orderId,
          partId: partId,
        );
      case riderAssignedType:
        // both of these open the order they are about, so neither is usable
        // without one
        if (orderId == null) return null;
        return PushMessage(
          type: riderAssignedType,
          orderId: orderId,
          partId: partId,
        );
      case riderReadyType:
        if (orderId == null) return null;
        return PushMessage(
          type: riderReadyType,
          orderId: orderId,
          partId: partId,
        );
      case announcementType:
        // the words come with it: an announcement is the one push that carries
        // sentences, in the language the server picked for this phone
        return PushMessage(
          type: announcementType,
          title: data['title'] is String ? data['title'] as String : null,
          body: data['body'] is String ? data['body'] as String : null,
        );
      case riderPoolType:
        // a pool push is about an order he may take, so it is useless without
        // the order id; the part is not his yet and may be null
        if (orderId == null) return null;
        return PushMessage(
          type: riderPoolType,
          orderId: orderId,
          partId: partId,
        );
      case riderHeldType:
        if (orderId == null) return null;
        return PushMessage(
          type: riderHeldType,
          orderId: orderId,
          partId: partId,
        );
      default:
        return null;
    }
  }
}
