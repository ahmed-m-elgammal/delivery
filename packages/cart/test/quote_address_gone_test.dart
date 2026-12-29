import 'dart:ui' show Locale, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:cart/cart.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// `quote_cart:no_address` covers two situations: the customer has no address at
/// all, and the address this order was going to was deleted on another phone.
/// The app told the second apart by "an address was named", which is also true
/// for a customer whose only address was just deleted: they were told to choose
/// another one from a list of none.
class _RefusingQuote implements CartQuoteSource {
  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  }) async => throw const OrderFailure('quote_cart:no_address');
}

class _Book implements AddressBook {
  _Book(this.rows);

  final List<CustomerAddress> rows;

  @override
  Future<List<CustomerAddress>> addresses() async => rows;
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

Future<void> _pump(WidgetTester tester, List<CustomerAddress> rows) async {
  await pumpCart(
    tester,
    const Locale('en'),
    empty: false,
    size: const Size(1170, 2532),
    quoteSource: _RefusingQuote(),
    addressBook: _Book(rows),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('the only address went away: the customer needs one', (
    tester,
  ) async {
    await _pump(tester, const [_home]);

    expect(
      find.text('Add a delivery address to place the order.'),
      findsOneWidget,
    );
    expect(find.textContaining('Choose another one'), findsNothing);
  });

  testWidgets('another address is saved: pick it', (tester) async {
    await _pump(tester, const [_home, _work]);

    expect(
      find.text(
        'The address this order was going to is no longer saved. Choose '
        'another address, or add one.',
      ),
      findsOneWidget,
    );
  });

  test('the list is read again, so an empty list is not called a choice', () async {
    // the second address was deleted on another phone: the cart's copy still
    // holds it, and telling the customer to pick one from an empty list is the
    // same defect in a smaller place
    final book = _ShrinkingBook();
    final cart = InMemoryCartRepository.fixture();
    final vm = CartViewModel(
      cartRepository: cart,
      promoRepository: const FakePromoRepository(),
      ordersRepository: InMemoryOrdersRepository(),
      quoteSource: _RefusingQuote(),
      addressBook: book,
    );
    await pumpEventQueue();

    // the refusal re-reads the book, so the picker the customer is sent to
    // holds what the server holds, not the copy from before the delete
    expect(book.reads, greaterThan(1));
    expect(vm.addresses, hasLength(1));
    vm.dispose();
  });
}

class _ShrinkingBook implements AddressBook {
  int reads = 0;

  @override
  Future<List<CustomerAddress>> addresses() async {
    reads++;
    return reads == 1 ? const [_home, _work] : const [_home];
  }
}
