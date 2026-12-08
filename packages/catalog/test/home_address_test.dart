import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the saved address the shell reads reaches the header', () async {
    final vm = HomeViewModel(
      repository: const FakeCatalogRepository(),
      addressLoader: () async => 'شارع الشهيد، العريش',
    );

    await vm.load();

    expect(vm.addressLine, 'شارع الشهيد، العريش');
    expect(vm.data, isNotNull);
  });

  test('a failed address read leaves the home standing', () async {
    final vm = HomeViewModel(
      repository: const FakeCatalogRepository(),
      addressLoader: () async => throw StateError('no address'),
    );

    await vm.load();

    expect(vm.addressLine, isNull);
    expect(vm.data, isNotNull);
    expect(vm.failed, isFalse);
  });

  test('no address loader is a home with no address line', () async {
    final vm = HomeViewModel(repository: const FakeCatalogRepository());

    await vm.load();

    expect(vm.addressLine, isNull);
    expect(vm.data, isNotNull);
  });
}
