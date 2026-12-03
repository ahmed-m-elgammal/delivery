import 'package:catalog/catalog_testing.dart';
import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CartViewModel', () {
    test('totals come from the fixture cart in integer piasters', () {
      final vm = CartViewModel(
        cartRepository: InMemoryCartRepository.fixture(),
      );
      addTearDown(vm.dispose);

      // shawarma 70 EGP + falafel 25 EGP, delivery 15 EGP
      expect(vm.parts, hasLength(1));
      expect(vm.isEmpty, isFalse);
      expect(vm.itemsSubtotalPiasters, 9500);
      expect(vm.deliveryPiasters, 1500);
      expect(vm.totalPiasters, 11000);
    });

    test('setQuantity updates the line and the totals', () {
      final repo = InMemoryCartRepository.fixture();
      final vm = CartViewModel(cartRepository: repo);
      addTearDown(vm.dispose);

      vm.setQuantity('abu-tarek', 'chicken-shawarma', 3);
      // 3 * 7000 + 2500 = 23500, plus 1500 delivery
      expect(vm.itemsSubtotalPiasters, 23500);
      expect(vm.totalPiasters, 25000);
      expect(repo.cart.value.itemCount, 4);
    });

    test('stepping down to 0 removes the line', () {
      final repo = InMemoryCartRepository.fixture();
      final vm = CartViewModel(cartRepository: repo);
      addTearDown(vm.dispose);

      vm.setQuantity('abu-tarek', 'falafel', 0);
      expect(vm.parts.single.lines, hasLength(1));
      expect(vm.itemsSubtotalPiasters, 7000);
    });

    test('removing the last line empties the cart', () {
      final repo = InMemoryCartRepository.fixture();
      final vm = CartViewModel(cartRepository: repo);
      addTearDown(vm.dispose);

      vm.setQuantity('abu-tarek', 'chicken-shawarma', 0);
      vm.setQuantity('abu-tarek', 'falafel', 0);
      expect(vm.isEmpty, isTrue);
      expect(vm.parts, isEmpty);
      expect(repo.cart.value.itemCount, 0);
      expect(repo.cart.value.totalPiasters, 0);
    });

    test('special request note lives in the view model', () {
      final vm = CartViewModel(
        cartRepository: InMemoryCartRepository.fixture(),
      );
      addTearDown(vm.dispose);

      expect(vm.note, '');
      vm.setNote('no spicy');
      expect(vm.note, 'no spicy');
      vm.setNote('call me when you arrive');
      expect(vm.note, 'call me when you arrive');
    });

    test('unknown ids are ignored', () {
      final vm = CartViewModel(
        cartRepository: InMemoryCartRepository.fixture(),
      );
      addTearDown(vm.dispose);

      vm.setQuantity('no-such-vendor', 'chicken-shawarma', 5);
      vm.setQuantity('abu-tarek', 'no-such-product', 5);
      expect(vm.itemsSubtotalPiasters, 9500);
    });
  });
}
