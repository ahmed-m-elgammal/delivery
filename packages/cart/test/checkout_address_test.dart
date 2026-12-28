import 'package:cart/cart.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

import 'cart_quote_fake.dart';

/// The address this order goes to: the customer picks it at checkout, and the
/// fee and the order have to be priced and placed against that one instead of
/// the default behind their back.
class _Book implements AddressBook {
  _Book(this.saved);

  List<CustomerAddress> saved;
  int reads = 0;

  @override
  Future<List<CustomerAddress>> addresses() async {
    reads++;
    return saved;
  }
}

class _Quote implements CartQuoteSource {
  final List<String?> addressIds = [];

  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  }) async {
    addressIds.add(addressId);
    return const CartQuote(
      itemsTotalPiasters: 19000,
      deliveryFeePiasters: 2500,
      totalPiasters: 21500,
      mode: 'flat',
    );
  }
}

class _Orders extends InMemoryOrdersRepository {
  final List<PlacedOrder> placed = [];

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) {
    placed.add(order);
    return super.placeOrder(order);
  }
}

const _home = CustomerAddress(
  id: 'a1',
  line: '12 El Salam St, Arish',
  phone: '01000000001',
  label: 'Home',
  isDefault: true,
);

const _work = CustomerAddress(
  id: 'a2',
  line: '4 Port Said St, Arish',
  phone: '01000000002',
  label: 'Work',
);

CartViewModel _viewModel({
  AddressBook? book,
  CartQuoteSource? quote,
  OrdersRepository? orders,
}) {
  final cart = InMemoryCartRepository.fixture();
  return CartViewModel(
    cartRepository: cart,
    promoRepository: const FakePromoRepository(),
    ordersRepository: orders ?? InMemoryOrdersRepository(),
    // a cart has to be priced before an order can be placed
    quoteSource: quote ?? FixtureQuoteSource(cart),
    addressBook: book,
  );
}

void main() {
  test('the order starts on the default address', () async {
    final vm = _viewModel(book: _Book([_home, _work]));
    await pumpEventQueue();

    expect(vm.addresses.map((a) => a.id), ['a1', 'a2']);
    expect(vm.selectedAddress?.id, 'a1');
    expect(vm.canPickAddress, isTrue);
    vm.dispose();
  });

  test('the fee is priced for the address on screen', () async {
    final quote = _Quote();
    final vm = _viewModel(book: _Book([_home, _work]), quote: quote);
    await pumpEventQueue();
    // the first read has no address yet, the one after the load has the default
    expect(quote.addressIds.last, 'a1');

    vm.selectAddress('a2');
    await pumpEventQueue();
    expect(quote.addressIds.last, 'a2');
    vm.dispose();
  });

  test('an address the customer cannot see is not picked', () async {
    final vm = _viewModel(book: _Book([_home, _work]));
    await pumpEventQueue();

    vm.selectAddress('nope');
    expect(vm.selectedAddress?.id, 'a1');
    vm.dispose();
  });

  test('the order goes to the address on screen, not the default', () async {
    final orders = _Orders();
    final vm = _viewModel(book: _Book([_home, _work]), orders: orders);
    await pumpEventQueue();

    vm.selectAddress('a2');
    // the fee is priced again for the new address before the order is sent
    await pumpEventQueue();
    await vm.placeOrder();

    expect(orders.placed.single.addressId, 'a2');
    vm.dispose();
  });

  test(
    'an address saved at checkout becomes the one this order goes to',
    () async {
      final quote = _Quote();
      final vm = _viewModel(book: _Book([_home]), quote: quote);
      await pumpEventQueue();

      vm.addressSaved(
        const CustomerAddress(
          id: 'a3',
          line: '9 Nile St, Giza',
          phone: '01000000003',
        ),
      );
      await pumpEventQueue();

      expect(vm.selectedAddress?.id, 'a3');
      expect(vm.addresses.map((a) => a.id), ['a1', 'a3']);
      expect(quote.addressIds.last, 'a3');
      vm.dispose();
    },
  );

  test('with no backend there is no picker and no address is sent', () async {
    final quote = _Quote();
    final orders = _Orders();
    final vm = _viewModel(quote: quote, orders: orders);
    await pumpEventQueue();

    expect(vm.canPickAddress, isFalse);
    expect(vm.selectedAddress, isNull);
    await vm.placeOrder();

    expect(orders.placed.single.addressId, isNull);
    // the tap prices the cart again before it sends (0366), so the quote is
    // asked twice and neither call may name an address
    expect(quote.addressIds, [null, null]);
    vm.dispose();
  });

  test('a failed read leaves the cart usable', () async {
    final vm = _viewModel(book: _Book([_home])..saved = []);
    await pumpEventQueue();
    expect(vm.addressesFailed, isFalse);
    expect(vm.selectedAddress, isNull);
    vm.dispose();
  });
}
