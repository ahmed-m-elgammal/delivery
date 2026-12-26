import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('view model loads fixture home data', () async {
    final vm = HomeViewModel(repository: const FakeCatalogRepository());
    expect(vm.data, isNull);
    expect(vm.failed, isFalse);

    await vm.load();

    expect(vm.failed, isFalse);
    final data = vm.data;
    expect(data, isNotNull);
    expect(data!.address('en'), 'El Salam St, Al Arish');
    expect(data.address('ar'), 'شارع السلام، العريش');
    expect(data.cartItemCount, 2);
    expect(data.activeOrder, isNotNull);
    expect(data.lastOrder, isNotNull);
    expect(data.promos, isNotEmpty);
    // the row is the read's answer: which kinds have a shop open right now
    expect(vm.vendorKinds.map((kind) => kind.code), ['restaurant', 'market']);
    expect(data.vendors, isNotEmpty);
  });

  test('fixture money is integer piasters', () async {
    final vm = HomeViewModel(repository: const FakeCatalogRepository());
    await vm.load();
    final data = vm.data!;
    expect(data.lastOrder!.totalPiasters, 9500);
    expect(
      data.vendors.every((vendor) => vendor.deliveryFeePiasters >= 0),
      isTrue,
    );
  });

  test('the map toggle swaps the view and latches the first open', () {
    final vm = HomeViewModel(repository: const FakeCatalogRepository());
    expect(vm.showMap, isFalse);
    // nothing fetches the archive for a customer who never taps it
    expect(vm.mapOpened, isFalse);
    vm.toggleMap();
    expect(vm.showMap, isTrue);
    expect(vm.mapOpened, isTrue);
    vm.toggleMap();
    expect(vm.showMap, isFalse);
    // and it stays built, so switching back to the map is instant
    expect(vm.mapOpened, isTrue);
  });

  test('tab selection switches the shell tab', () {
    final vm = HomeViewModel(repository: const FakeCatalogRepository());
    expect(vm.selectedTab, 0);
    vm.selectTab(2);
    expect(vm.selectedTab, 2);
    vm.selectTab(2);
    expect(vm.selectedTab, 2);
  });
}
