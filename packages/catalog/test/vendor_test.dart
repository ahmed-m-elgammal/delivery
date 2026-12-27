import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('view model loads fixture vendor page data', () async {
    final vm = VendorViewModel(
      vendorId: 'abu-tarek',
      repository: const FakeCatalogRepository(),
      cartRepository: InMemoryCartRepository.fixture(),
    );
    expect(vm.data, isNull);

    await vm.load();

    expect(vm.failed, isFalse);
    final data = vm.data!;
    expect(data.vendor.id, 'abu-tarek');
    expect(data.branchUnavailable, isFalse);
    // Ali 52401086 info block: categories line + who delivers
    expect(data.vendor.fleet, DeliveryFleet.vendor);
    expect(data.vendor.categories('en'), 'Falafel - Grills - Tagines - Meals');
    expect(data.vendor.categories('ar'), 'فلافل - مشويات - طواجن - وجبات');
    // 52413705 menu rows: products carry a bilingual description line
    final shawarma = data.products.firstWhere(
      (p) => p.id == 'chicken-shawarma',
    );
    expect(shawarma.description('en'), contains('garlic sauce'));
    expect(shawarma.description('ar'), contains('ثومية'));
    expect(data.sections, hasLength(4));
    expect(data.products, hasLength(7));
    // fixture cart starts at the wireframe's 2 items, 95 EGP
    expect(vm.cart.value.itemCount, 2);
    expect(vm.cart.value.totalPiasters, 9500);
  });

  test('section filter narrows the grid', () async {
    final vm = VendorViewModel(
      vendorId: 'abu-tarek',
      repository: const FakeCatalogRepository(),
      cartRepository: InMemoryCartRepository.fixture(),
    );
    await vm.load();

    expect(vm.selectedSectionId, isNull);
    expect(vm.products, hasLength(7));

    vm.selectSection('grills');
    expect(vm.products, hasLength(3));
    expect(
      vm.products.every((product) => product.sectionId == 'grills'),
      isTrue,
    );

    vm.selectSection(null);
    expect(vm.products, hasLength(7));
  });

  test('add to cart updates count and total in integer piasters; sold '
      'out is refused', () async {
    final vm = VendorViewModel(
      vendorId: 'abu-tarek',
      repository: const FakeCatalogRepository(),
      cartRepository: InMemoryCartRepository.fixture(),
    );
    await vm.load();

    final shawarma = vm.products.firstWhere((p) => p.id == 'chicken-shawarma');
    vm.addToCart(shawarma);
    expect(vm.cart.value.itemCount, 3);
    expect(vm.cart.value.totalPiasters, 9500 + 7000);

    final falafel = vm.products.firstWhere((p) => p.id == 'falafel');
    vm.addToCart(falafel);
    expect(vm.cart.value.itemCount, 3);
    expect(vm.cart.value.totalPiasters, 9500 + 7000);
  });
}
