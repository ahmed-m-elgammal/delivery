import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';

import 'support/fake_orders.dart';

/// The rider's refusal action (0214): who may take it, what it records, and the
/// two refusals the server can answer with.
void main() {
  Map<String, dynamic> card(String status) => <String, dynamic>{
    'part_id': 'p1',
    'number': '1001',
    'status': status,
    'vendor_name_ar': 'مطعم',
    'vendor_name_en': 'Resto',
    'cash_piasters': 0,
    'cash_to_collect_piasters': 0,
    'delivery_fee_piasters': 2500,
    'delivery_fee_collected': false,
    'items_piasters': 8000,
    'lines': <dynamic>[],
  };

  RiderOrderViewModel model(String status, FakeActions actions) =>
      RiderOrderViewModel(
        order: RiderOrder.fromJson(card(status)),
        actions: actions,
      );

  test('the action is offered at the door only', () {
    for (final status in ['picked_up', 'on_the_way']) {
      expect(model(status, FakeActions(const [])).canRefuse, isTrue,
          reason: status);
    }
    for (final status in ['placed', 'accepted', 'preparing', 'ready',
                          'delivered', 'cancelled', 'refused']) {
      expect(model(status, FakeActions(const [])).canRefuse, isFalse,
          reason: status);
    }
  });

  test('recording it sends the part and the reason, and marks the order changed',
      () async {
    final actions = FakeActions(const []);
    final vm = model('on_the_way', actions);
    final done = await vm.refuse('wrong_item');
    expect(done, isTrue);
    expect(actions.refusals, ['p1:wrong_item']);
    expect(vm.refused, isTrue);
    expect(vm.changed, isTrue);
    expect(vm.problem, RiderStepProblem.none);
  });

  test('a second refusal on the same part is told, not retried', () async {
    final actions = FakeActions(const [])
      ..refuseStep = const RefusalAlreadyRecordedException();
    final vm = model('on_the_way', actions);
    expect(await vm.refuse('damaged'), isFalse);
    expect(vm.problem, RiderStepProblem.alreadyRefused);
    expect(vm.refused, isFalse);
    expect(vm.changed, isTrue);
  });

  test('a reason the rider may not give is its own problem', () async {
    final actions = FakeActions(const [])
      ..refuseStep = const RefusalReasonNotAllowedException();
    final vm = model('on_the_way', actions);
    expect(await vm.refuse('theft'), isFalse);
    expect(vm.problem, RiderStepProblem.refusalNotAllowed);
  });

  test('a step that moved under him is the same wrong-step problem', () async {
    final actions = FakeActions(const [])..refuseStep = const WrongStepException();
    final vm = model('on_the_way', actions);
    expect(await vm.refuse('damaged'), isFalse);
    expect(vm.problem, RiderStepProblem.wrongStep);
  });

  test('nothing is sent when the bag is not at the door', () async {
    final actions = FakeActions(const []);
    final vm = model('ready', actions);
    expect(await vm.refuse('damaged'), isFalse);
    expect(actions.refusals, isEmpty);
  });

  test('the nine door reasons are the list, and theft is not one of them', () {
    expect(riderRefusalReasons, hasLength(9));
    expect(riderRefusalReasons, isNot(contains('theft')));
    expect(riderRefusalReasons.first, 'wrong_item');
  });
}
