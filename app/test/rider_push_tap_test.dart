import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/rider/rider_wiring.dart';
import 'package:notifications/notifications.dart';
import 'package:rider/rider.dart';

class _Store implements RiderSideStore {
  RiderSide? saved;

  @override
  Future<RiderSide?> read(String userId) async => saved;

  @override
  Future<void> write(String userId, RiderSide side) async => saved = side;
}

/// A tap on a rider push is the tap that decides where the app lands: the rider
/// side, with the bag the push named kept for the home to open. That is true
/// whichever side the app was on when the push arrived.
void main() {
  tearDown(() => riderPushedOnOpen.value = null);

  test('a tapped rider push takes the rider side and keeps the bag', () async {
    final store = _Store();
    final side = RiderSideChoice(store: store, userId: () => 'user-1');
    final part = ValueNotifier<String?>(null);
    addTearDown(part.dispose);

    takeRiderPush(
      PushMessage.fromData({
        'type': PushMessage.riderAssignedType,
        'order_id': 'order-1',
        'part_id': 'part-1',
      })!,
      side: side,
      order: part,
    );
    await Future<void>.delayed(Duration.zero);

    expect(store.saved, RiderSide.rider, reason: 'the gate reads this');
    expect(part.value, 'part-1', reason: 'the card the home opens');
    expect(riderPushedOnOpen.value?.partId, 'part-1');
  });

  test('the second bag of an order takes the rider side too', () async {
    final store = _Store();
    final side = RiderSideChoice(store: store, userId: () => 'user-1');
    final part = ValueNotifier<String?>(null);
    addTearDown(part.dispose);

    takeRiderPush(
      PushMessage.fromData({
        'type': PushMessage.riderSecondBagType,
        'order_id': 'order-1',
        'part_id': 'part-2',
      })!,
      side: side,
      order: part,
    );
    await Future<void>.delayed(Duration.zero);

    expect(store.saved, RiderSide.rider);
    expect(part.value, 'part-2');
  });
}
