import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The sheet behind the special request row, in both languages, and the failed
/// price state. The line items sheet has no frame any more: the checkout's
/// first step draws the lines itself, so there is no info button and no sheet.
void main() {
  setUpAll(loadBrandFonts);

  const phone = Size(1170, 2532);

  Future<void> capture(
    WidgetTester tester,
    Locale locale,
    String name,
    Future<void> Function() open,
  ) async {
    await pumpCart(tester, locale, empty: false, size: phone);
    await open();
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('the failed price state, English', (tester) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: phone,
      quoteSource: const _FailingQuote(),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/checkout_quote_failed_en.png'),
    );
  });

  testWidgets('the special request sheet, English', (tester) async {
    await capture(tester, const Locale('en'), 'checkout_note_sheet_en', () async {
      await tester.tap(find.text('Special request (optional)'));
    });
  });

  testWidgets('the special request sheet, Arabic', (tester) async {
    await capture(tester, const Locale('ar'), 'checkout_note_sheet_ar', () async {
      await tester.tap(find.text('طلب خاص (اختياري)'));
    });
  });
}


/// A quote that fails, so the failed-price state can be captured: no total,
/// the reason, and Place order waiting.
class _FailingQuote implements CartQuoteSource {
  const _FailingQuote();

  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  }) async => throw StateError('offline');
}
