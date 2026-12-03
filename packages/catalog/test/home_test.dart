import 'package:catalog/catalog.dart';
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
    expect(data!.categories, isNotEmpty);
    expect(data.vendors, isNotEmpty);
    expect(data.address('en'), 'Maadi, Cairo');
    expect(data.address('ar'), 'المعادي، القاهرة');
  });

  test('view model starts unfiltered and selecting a category filters',
      () async {
    final vm = HomeViewModel(repository: const FakeCatalogRepository());
    await vm.load();

    expect(vm.selectedCategoryId, isNull);
    final all = vm.vendors.length;

    final categoryId = vm.categories.first.id;
    vm.selectCategory(categoryId);
    expect(vm.selectedCategoryId, categoryId);
    expect(vm.vendors, isNotEmpty);
    expect(
      vm.vendors.every((vendor) => vendor.categoryId == categoryId),
      isTrue,
    );
    expect(vm.vendors.length, lessThan(all));

    // tapping the selected category again clears the filter
    vm.selectCategory(categoryId);
    expect(vm.selectedCategoryId, isNull);
    expect(vm.vendors.length, all);
  });

  test('tab selection switches the shell tab', () {
    final vm = HomeViewModel(repository: const FakeCatalogRepository());
    expect(vm.selectedTab, 0);
    vm.selectTab(2);
    expect(vm.selectedTab, 2);
  });
}
