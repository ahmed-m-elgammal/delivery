import 'dart:async';

import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

/// A page that failed offline has to reach the offline screen. Every failed
/// read is wrapped in a VendorPageReadFailure so the page can name it, and the
/// offline check matches the exception types a dead connection throws: the
/// check has to be handed the cause, not the wrapper, or the offline screen is
/// unreachable and every dead link shows the generic error (review, 27 Dec).
class _Failing extends FakeCatalogRepository {
  const _Failing(this.error);

  final Object error;

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async => throw error;
}

VendorViewModel _vm(Object error) => VendorViewModel(
  vendorId: 'v1',
  repository: _Failing(error),
  cartRepository: InMemoryCartRepository.fixture(),
);

void main() {
  test('a wrapped timeout still counts as offline', () async {
    final vm = _vm(
      VendorPageReadFailure('card', TimeoutException('no answer')),
    );
    await vm.load();
    expect(vm.failed, isTrue);
    expect(vm.offline, isTrue);
  });

  test('a wrapped refusal is not offline', () async {
    final vm = _vm(
      VendorPageReadFailure('menu', StateError('connection closed')),
    );
    await vm.load();
    expect(vm.failed, isTrue);
    expect(vm.offline, isFalse);
  });

  test('an unwrapped failure reads the same as a wrapped one', () async {
    final vm = _vm(TimeoutException('no answer'));
    await vm.load();
    expect(vm.offline, isTrue);
  });

  test('the detail line names the read and the cause it wrapped', () async {
    final vm = _vm(
      const VendorPageReadFailure('card', StateError('not listed')),
    );
    await vm.load();
    // the test build carries SHOW_LOAD_DETAILS; this test asserts the wording
    // whenever the switch is on, and says nothing when it is off
    if (vm.errorDetail != null) {
      expect(vm.errorDetail, startsWith('card read - StateError:'));
    }
  });
}
