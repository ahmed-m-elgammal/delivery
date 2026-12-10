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

  test('a pick reaches the header as the address it shows', () async {
    final vm = HomeViewModel(
      repository: const FakeCatalogRepository(),
      addressLoader: () async => 'شارع الشهيد، العريش',
      addressPicker: () async => '4 Port Said St, Arish',
    );

    await vm.load();
    await vm.changeAddress();

    expect(vm.addressLine, '4 Port Said St, Arish');
    expect(vm.canChangeAddress, isTrue);
  });

  test('a dismissed picker leaves the address on screen', () async {
    final vm = HomeViewModel(
      repository: const FakeCatalogRepository(),
      addressLoader: () async => 'شارع الشهيد، العريش',
      addressPicker: () async => null,
    );

    await vm.load();
    await vm.changeAddress();

    expect(vm.addressLine, 'شارع الشهيد، العريش');
  });

  test('a picker that fails leaves the address on screen', () async {
    final vm = HomeViewModel(
      repository: const FakeCatalogRepository(),
      addressLoader: () async => 'شارع الشهيد، العريش',
      addressPicker: () async => throw StateError('no address book'),
    );

    await vm.load();
    await vm.changeAddress();

    expect(vm.addressLine, 'شارع الشهيد، العريش');
    expect(vm.failed, isFalse);
  });

  test('no picker is a header that cannot change the address', () async {
    final vm = HomeViewModel(repository: const FakeCatalogRepository());

    await vm.load();
    await vm.changeAddress();

    expect(vm.canChangeAddress, isFalse);
    expect(vm.addressLine, isNull);
  });

  test('no address loader is a home with no address line', () async {
    final vm = HomeViewModel(repository: const FakeCatalogRepository());

    await vm.load();

    expect(vm.addressLine, isNull);
    expect(vm.data, isNotNull);
  });
}
