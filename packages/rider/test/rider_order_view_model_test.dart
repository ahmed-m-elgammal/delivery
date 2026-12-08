import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';

import 'support/fake_orders.dart';

RiderOrderViewModel vm(String status, FakeActions actions) =>
    RiderOrderViewModel(
      order: RiderOrder.fromJson(card(status: status)),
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
}
