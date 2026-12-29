import 'dart:ui' show Locale, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The refused card offered one action, "Try again", for every refusal. For
/// three of them a retry re-sends the same request and returns the same
/// sentence: there is no address, the address is gone, or the session ended.
class _RefusingQuote implements CartQuoteSource {
  _RefusingQuote(this.code);

  final String code;

  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  }) async => throw OrderFailure(code);
}

Future<void> _pump(WidgetTester tester, String code, {AddressBook? book}) async {
  await pumpCart(
    tester,
    const Locale('en'),
    empty: false,
    size: const Size(1170, 2532),
    quoteSource: _RefusingQuote(code),
    addressBook: book,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadBrandFonts);

  for (final code in const [
    'quote_cart:no_address',
    'quote_cart:not_signed_in',
    'quote_cart:address_gone',
  ]) {
    testWidgets('$code offers no retry that cannot work', (tester) async {
      await _pump(tester, code);

      // the sentence already names the action that helps; a retry would send
      // the same request and draw the same line again
      expect(find.text('Try again'), findsNothing);
    });
  }

  testWidgets('a refusal a retry can clear keeps its retry', (tester) async {
    await _pump(tester, 'quote_cart:item_unavailable');

    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('an unknown refusal keeps its retry', (tester) async {
    await _pump(tester, 'quote_cart:brand_new_reason');

    expect(find.text('Try again'), findsOneWidget);
  });
}
