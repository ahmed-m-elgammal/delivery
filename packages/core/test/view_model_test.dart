import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

class _CounterViewModel extends ViewModel {
  int count = 0;

  Future<void> increment() async {
    await runBusy(() async {
      count++;
    });
  }
}

void main() {
  test('runBusy toggles busy and runs the action', () async {
    final vm = _CounterViewModel();
    final states = <bool>[];
    vm.addListener(() => states.add(vm.busy));

    expect(vm.busy, isFalse);
    await vm.increment();

    expect(vm.count, 1);
    expect(vm.busy, isFalse);
    expect(states, [true, false]);
  });

  test('setErrorKey stores the localization key and notifies', () {
    final vm = _CounterViewModel();
    var notified = 0;
    vm.addListener(() => notified++);

    vm.setErrorKey('error.network');

    expect(vm.errorKey, 'error.network');
    expect(notified, 1);
  });
}
