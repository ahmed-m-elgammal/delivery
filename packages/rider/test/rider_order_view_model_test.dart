import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';

import 'support/fake_orders.dart';

RiderOrderViewModel vm(
  String status,
  FakeActions actions, {
  bool feeCollected = false,
}) => RiderOrderViewModel(
  order: RiderOrder.fromJson(card(status: status, feeCollected: feeCollected)),
  actions: actions,
);

void main() {
  test('the next step follows the flow and ends after delivered', () {
    expect(nextRiderAction('accepted'), 'picked_up');
    expect(nextRiderAction('ready'), 'picked_up');
    expect(nextRiderAction('picked_up'), 'on_the_way');
    expect(nextRiderAction('on_the_way'), 'delivered');
    expect(nextRiderAction('delivered'), isNull);
    expect(nextRiderAction('preparing'), isNull);
  });

  test(
    'a tap takes the step for the current status and shows the new card',
    () async {
      final actions = FakeActions([card(status: 'picked_up')]);
      final m = vm('ready', actions);
      expect(await m.advance(), isTrue);
      expect(actions.taken, ['p1:picked_up']);
      expect(m.order.status, 'picked_up');
      expect(m.nextAction, 'on_the_way');
      expect(m.changed, isTrue);
      expect(m.problem, RiderStepProblem.none);
    },
  );

  test('a second tap while the first runs is ignored', () async {
    final actions = FakeActions([card(status: 'picked_up')]);
    final m = vm('ready', actions);
    final a = m.advance();
    final b = m.advance();
    expect(await b, isFalse);
    await a;
    expect(actions.taken, hasLength(1));
  });

  test(
    'a bag that was already moved reports wrong step and asks for a refresh',
    () async {
      final m = vm('ready', FakeActions([const WrongStepException()]));
      expect(await m.advance(), isFalse);
      expect(m.problem, RiderStepProblem.wrongStep);
      expect(m.order.status, 'ready');
      expect(m.changed, isTrue);
    },
  );

  test('a bag taken off this rider reports not yours', () async {
    final m = vm('ready', FakeActions([const NotYourOrderException()]));
    await m.advance();
    expect(m.problem, RiderStepProblem.notYours);
  });

  test('any other failure is retryable and changes nothing', () async {
    final m = vm('ready', FakeActions([Exception('offline')]));
    await m.advance();
    expect(m.problem, RiderStepProblem.failed);
    expect(m.changed, isFalse);
    expect(m.nextAction, 'picked_up');
  });

  test('delivered is the last step', () async {
    final m = vm('on_the_way', FakeActions([card(status: 'delivered')]));
    expect(await m.advance(), isTrue);
    expect(m.nextAction, isNull);
  });

  test('the way out opens before pickup and closes at it', () {
    for (final status in ['placed', 'accepted', 'preparing', 'ready']) {
      expect(vm(status, FakeActions([card()])).canDrop, isTrue, reason: status);
    }
    for (final status in ['picked_up', 'on_the_way', 'delivered']) {
      expect(vm(status, FakeActions([card()])).canDrop, isFalse, reason: status);
    }
  });

  test('an order handed back is gone from him and the list is stale', () async {
    final actions = FakeActions([card()]);
    final m = vm('ready', actions);
    expect(await m.drop(), isTrue);
    expect(actions.dropped, ['p1']);
    expect(m.dropped, isTrue);
    expect(m.changed, isTrue);
    expect(m.canDrop, isFalse);
    expect(m.problem, RiderStepProblem.none);
  });

  test('a second tap on the way out does nothing', () async {
    final actions = FakeActions([card()]);
    final m = vm('ready', actions);
    final first = m.drop();
    final second = m.drop();
    expect(await first, isTrue);
    expect(await second, isFalse);
    expect(actions.dropped, ['p1']);
  });

  test('a drop past pickup says why, and the action is gone', () async {
    final m = vm(
      'ready',
      FakeActions([card()], dropStep: const AfterPickupException()),
    );
    expect(await m.drop(), isFalse);
    expect(m.problem, RiderStepProblem.afterPickup);
    expect(m.dropped, isFalse);
    expect(m.changed, isTrue);
    // the server said the order moved on, so the client stops offering the
    // action rather than leaving a control that can only fail
    expect(m.pastPickup, isTrue);
    expect(m.canDrop, isFalse);
  });

  test('a bag whose order fee is already ledgered offers no way out', () {
    final m = vm(
      'ready',
      FakeActions([card(feeCollected: true)]),
      feeCollected: true,
    );
    expect(m.pastPickup, isTrue);
    expect(m.canDrop, isFalse);
  });

  test('a drop the server no longer knows reports not yours', () async {
    final m = vm(
      'ready',
      FakeActions([card()], dropStep: const NotYourOrderException()),
    );
    expect(await m.drop(), isFalse);
    expect(m.problem, RiderStepProblem.notYours);
    expect(m.dropped, isFalse);
  });

  test('a drop that fails for any other reason changes nothing', () async {
    final m = vm(
      'ready',
      FakeActions([card()], dropStep: Exception('offline')),
    );
    expect(await m.drop(), isFalse);
    expect(m.problem, RiderStepProblem.failed);
    expect(m.changed, isFalse);
    expect(m.canDrop, isTrue);
  });

  test('a bag past pickup is not offered the way out at all', () async {
    final actions = FakeActions([card()]);
    final m = vm('picked_up', actions);
    expect(await m.drop(), isFalse);
    expect(actions.dropped, isEmpty);
  });
}
