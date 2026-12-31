import 'dart:ui' show Locale, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// `quote_cart` refuses a cart for nine different reasons (0359): no address,
/// an address deleted on another phone, a shop that cannot take orders, an item
/// gone from the menu, an item sold out, a sold-out option, a home kitchen
/// mixed with another shop, a shop with no branch, and distance pricing with an
/// address that has no map point.
///
/// Every one of them used to reach the customer as "We couldn't price your
/// order. Check your connection and try again.", which was only true for the
/// last one. These are the sentences the customer reads instead, one per
/// refusal the server can send.
class _RefusingQuote implements CartQuoteSource {
  _RefusingQuote(this.failure);

  /// What the read throws: an [OrderFailure] carrying the server's own code, or
  /// anything else for a read that never reached the server.
  final Object failure;

  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  }) async => throw failure;
}

/// An address book with a second address saved, so the quote is asked for the
/// first and a `no_address` answer means it went away with another one to pick.
class _Book implements AddressBook {
  @override
  Future<List<CustomerAddress>> addresses() async => const [
    CustomerAddress(
      id: 'a1',
      line: '12 El Salam St, Arish',
      phone: '01000000001',
      label: 'Home',
      isDefault: true,
    ),
    CustomerAddress(
      id: 'a2',
      line: '4 Port Said St, Arish',
      phone: '01000000002',
      label: 'Work',
    ),
  ];
}

Future<void> _pump(
  WidgetTester tester,
  Object failure, {
  AddressBook? book,
  Locale locale = const Locale('en'),
}) async {
  await pumpCart(
    tester,
    locale,
    empty: false,
    size: const Size(1170, 2532),
    quoteSource: _RefusingQuote(failure),
    addressBook: book,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('no address: the cart asks for a delivery address', (
    tester,
  ) async {
    await _pump(tester, const OrderFailure('quote_cart:no_address'));

    expect(
      find.text('Add a delivery address to place the order.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'We couldn\'t get your total just now. Check your connection and try '
        'again.',
      ),
      findsNothing,
    );
  });

  testWidgets('the address was deleted on another phone: pick another one', (
    tester,
  ) async {
    await _pump(
      tester,
      const OrderFailure('quote_cart:no_address'),
      book: _Book(),
    );

    expect(
      find.text(
        'The address this order was going to is no longer saved. Choose '
        'another address, or add one.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a shop with no branch: the shop cannot take orders', (
    tester,
  ) async {
    await _pump(tester, const OrderFailure('quote_cart:vendor_unavailable'));

    expect(
      find.text('The shop can\'t take orders right now. Your cart is still here.'),
      findsOneWidget,
    );
  });

  // one code covers three situations the customer cannot tell apart: an item
  // gone from the menu, an item sold out, and a shop that is switched off. A
  // refusal changes nothing in the cart, so the line does not say it did.
  testWidgets('an item that cannot be sold: check the lines', (tester) async {
    await _pump(tester, const OrderFailure('quote_cart:item_unavailable'));

    expect(
      find.text(
        'One of your items isn\'t available right now. Check the items and try '
        'again.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a sold-out option: the choice is sold out', (tester) async {
    await _pump(tester, const OrderFailure('quote_cart:option_unavailable'));

    expect(
      find.text('One of the choices on this item is sold out. Pick another one.'),
      findsOneWidget,
    );
  });

  testWidgets('a selection the item does not sell: the choices changed', (
    tester,
  ) async {
    await _pump(tester, const OrderFailure('quote_cart:options_invalid'));

    expect(
      find.text('This item\'s choices changed. Check the item and try again.'),
      findsOneWidget,
    );
  });

  testWidgets('a home kitchen mixed with another shop: her food alone', (
    tester,
  ) async {
    await _pump(tester, const OrderFailure('quote_cart:one_home_kitchen'));

    expect(
      find.text(
        'Home food comes on its own. Take the other shop out, or order from it '
        'separately.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('her food asked as pickup: it is delivered, not collected', (
    tester,
  ) async {
    await _pump(tester, const OrderFailure('quote_cart:pickup_home_kitchen'));

    expect(
      find.text(
        'Home food is delivered, not collected. Switch to delivery, or order '
        'from a shop that offers pickup.',
      ),
      findsOneWidget,
    );
  });

  // the same code covers a missing point on the address and one on the shop's
  // branch, and the server does not say which
  testWidgets('no map point: the line names both sides', (tester) async {
    await _pump(tester, const OrderFailure('quote_cart:no_location'));

    expect(
      find.text(
        'We can\'t deliver this order yet: the address or the shop has no spot '
        'on the map. Try another address, or get in touch from Help and '
        'we\'ll check the shop\'s side.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('signed out: the cart cannot price, and says so', (tester) async {
    await _pump(tester, const OrderFailure('quote_cart:not_signed_in'));

    expect(
      find.text('Sign in again to see your total.'),
      findsOneWidget,
    );
  });

  testWidgets('a fulfilment the server cannot read: choose one', (tester) async {
    await _pump(tester, const OrderFailure('quote_cart:invalid_fulfilment'));

    expect(
      find.text(
        'Choose delivery or pickup for this order, then try again.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a cart the server cannot read: check the items', (tester) async {
    await _pump(tester, const OrderFailure('quote_cart:invalid_lines'));

    expect(
      find.text(
        'We couldn\'t read your cart. Check the items and try again.',
      ),
      findsOneWidget,
    );
  });

  // the honest fallback, in two halves: a code we do not know is the server
  // answering, and a read that threw before it answered is the connection
  testWidgets('a refusal with no sentence of its own still says it failed', (
    tester,
  ) async {
    await _pump(tester, const OrderFailure('quote_cart:brand_new_reason'));

    expect(
      find.text(
        'We couldn\'t get your total just now. Try again in a moment.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a read that never reached the server: check the connection', (
    tester,
  ) async {
    await _pump(tester, StateError('offline'));

    expect(
      find.text(
        'We couldn\'t get your total just now. Check your connection and try '
        'again.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the Arabic cart says the same reason in Arabic', (tester) async {
    await _pump(
      tester,
      const OrderFailure('quote_cart:no_address'),
      locale: const Locale('ar'),
    );

    expect(find.text('ضيف عنوان توصيل علشان تقدر تطلب.'), findsOneWidget);
  });

  testWidgets('the Arabic cart has its own line for a signed-out quote', (
    tester,
  ) async {
    await _pump(
      tester,
      const OrderFailure('quote_cart:not_signed_in'),
      locale: const Locale('ar'),
    );

    expect(
      find.text('سجّل دخول تاني عشان تشوف الإجمالي.'),
      findsOneWidget,
    );
  });
}
