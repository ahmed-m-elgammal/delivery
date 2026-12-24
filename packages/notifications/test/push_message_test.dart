import 'package:flutter_test/flutter_test.dart';
import 'package:notifications/notifications.dart';

/// The rider pushes name the bag they are about, and a customer's status push is
/// not one of them. A held bag is named but opens nothing: the rider side hides
/// a held part (0314).
void main() {
  test('a rider push carries the bag it is about', () {
    final message = PushMessage.fromData({
      'type': PushMessage.riderReadyType,
      'order_id': 'order-1',
      'part_id': 'part-1',
    });
    expect(message, isNotNull);
    expect(message!.partId, 'part-1');
    expect(message.orderId, 'order-1');
    expect(message.opensRiderOrder, isTrue);
  });

  test('all three rider kinds open the rider side', () {
    for (final type in [
      PushMessage.riderAssignedType,
      PushMessage.riderReadyType,
      PushMessage.riderSecondBagType,
    ]) {
      final message = PushMessage.fromData({
        'type': type,
        'order_id': 'order-1',
        'part_id': 'part-1',
      });
      expect(message!.opensRiderOrder, isTrue, reason: type);
    }
  });

  test('a held bag is named, and opens nothing', () {
    final message = PushMessage.fromData({
      'type': PushMessage.riderHeldType,
      'order_id': 'order-1',
      'part_id': 'part-1',
    });
    expect(message!.partId, 'part-1');
    expect(message.opensRiderOrder, isFalse);
  });

  test('a customer status push is not a rider one', () {
    final message = PushMessage.fromData({
      'type': PushMessage.orderStatusType,
      'status_code': 'on_the_way',
      'order_id': 'order-1',
      'part_id': 'part-1',
    });
    expect(message!.opensRiderOrder, isFalse);
  });

  test('a missing or empty part id is null, not the empty string', () {
    expect(
      PushMessage.fromData({
        'type': PushMessage.riderAssignedType,
        'order_id': 'order-1',
        'part_id': '',
      })!.partId,
      isNull,
    );
    expect(
      PushMessage.fromData({
        'type': PushMessage.riderAssignedType,
        'order_id': 'order-1',
      })!.partId,
      isNull,
    );
  });
}
