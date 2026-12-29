import 'dart:ui' show Locale, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The promo card explained a missing price whenever it had none: while the
/// first read was in flight, and - worse - under a summary that had already said
/// the quote was refused. Two explanations for one state, and the promo one read
/// as "wait and it will come".
class _RefusingQuote implements CartQuoteSource {
  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  }) async => throw const OrderFailure('quote_cart:item_unavailable');
}

void main() {
  setUpAll(loadBrandFonts);

  const hint = 'You can add a code once your total is ready.';

  testWidgets('a refused quote does not also explain the code field', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 2532),
      quoteSource: _RefusingQuote(),
    );
    await tester.pumpAndSettle();
    await walkToPayment(tester, const Locale('en'));

    // the summary card already says why there is no price
    expect(
      find.textContaining('isn\'t available right now'),
      findsOneWidget,
    );
    expect(find.text(hint), findsNothing);
  });

  testWidgets('a build that can never price says why the code waits', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 2532),
      unpriced: true,
    );
    await walkToPayment(tester, const Locale('en'));

    expect(find.text(hint), findsOneWidget);
  });
}
