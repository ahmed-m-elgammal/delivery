import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

/// A vendor the fake menu does not serve, so the cart can hold another shop.
const _otherVendor = Vendor(
  id: 'rokna-cafe',
  nameEn: 'Rokna Cafe',
  nameAr: 'روكنا كافيه',
  typeEn: 'Cafe',
  typeAr: 'كافيه',
  etaMinMinutes: 20,
  etaMaxMinutes: 25,
  deliveryFeePiasters: 2500,
  status: VendorStatus.open,
  hoursLineEn: 'Open 9:00 AM - 11:00 PM',
  hoursLineAr: 'مفتوح ٩ ص - ١١ م',
  categoriesEn: ['Breakfast'],
  categoriesAr: ['فطار'],
  fleet: DeliveryFleet.marketak,
);

const _otherProduct = Product(
  id: 'rokna-latte',
  nameEn: 'Latte',
  nameAr: 'لاتيه',
  sectionId: 'drinks',
  pricePiasters: 4000,
  descriptionEn: 'Espresso and milk',
  descriptionAr: 'إسبريسو ولبن',
);

/// A cart that already holds another vendor, the state the rule is about.
InMemoryCartRepository _cartWithAnotherVendor() => InMemoryCartRepository(
  seed: const [
    CartVendorPart(
      vendor: _otherVendor,
      lines: [CartLine(product: _otherProduct, quantity: 1)],
    ),
  ],
);

void main() {
  test('an add from a second vendor asks first and leaves the cart alone', () async {
    final cart = _cartWithAnotherVendor();
    final vm = VendorViewModel(
      vendorId: 'abu-tarek',
      repository: const FakeCatalogRepository(),
      cartRepository: cart,
    );
    await vm.load();

    expect(
      vm.addToCart(vm.products.first),
      AddToCartOutcome.otherVendorInCart,
      reason: 'the cart holds another vendor, so nothing is added',
    );
    expect(cart.parts.value.single.vendor.id, 'rokna-cafe');
    expect(cart.cart.value.itemCount, 1);
  });

  test('a yes replaces the cart with this vendor', () async {
    final cart = _cartWithAnotherVendor();
    final vm = VendorViewModel(
      vendorId: 'abu-tarek',
      repository: const FakeCatalogRepository(),
      cartRepository: cart,
    );
    await vm.load();
    final product = vm.products.first;

    vm.startNewCart(product);

    expect(cart.parts.value, hasLength(1));
    expect(cart.parts.value.single.vendor.id, 'abu-tarek');
    expect(cart.parts.value.single.lines.single.product.id, product.id);
    expect(cart.cart.value.itemCount, 1);
  });

  test('adds to the same vendor never ask', () async {
    final cart = InMemoryCartRepository();
    final vm = VendorViewModel(
      vendorId: 'abu-tarek',
      repository: const FakeCatalogRepository(),
      cartRepository: cart,
    );
    await vm.load();
    final product = vm.products.first;

    expect(vm.addToCart(product), AddToCartOutcome.added);
    expect(vm.addToCart(product), AddToCartOutcome.added);
    expect(cart.parts.value.single.vendor.id, 'abu-tarek');
    expect(cart.cart.value.itemCount, 2);
  });
}
