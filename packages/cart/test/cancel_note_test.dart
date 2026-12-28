import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The checkout's free-cancel promise.
///
/// It used to follow a clock: five minutes from the tap, or an hour before a
/// chosen time, and both could name a moment that had already gone by the time
/// the customer read the line - the near-slot case said "60 minutes before your
/// time" about a deadline twenty minutes in the past. 0363 makes the promise a
/// moment only the shop can end, so the cart says the same thing whether a time
/// was chosen or not, and there is no number in it to be wrong.
void main() {
  setUpAll(loadBrandFonts);

  const size = Size(1170, 4200);
  // pinned for the same reason as everywhere else: a slot is a slot only if it
  // is after the clock the setter reads
  final clock = DateTime(2026, 12, 26, 18, 7);
  final slot = DateTime(2026, 12, 26, 20, 30);

  CartViewModel viewModelOf(WidgetTester tester) =>
      tester.widget<CartScreen>(find.byType(CartScreen)).viewModel!;

  testWidgets('a cart for now promises until the shop accepts', (tester) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: size,
      clock: () => clock,
    );
    await tester.pumpAndSettle();
    await walkToPayment(tester, const Locale('en'));
    expect(
      find.text('Cancel free until the shop accepts'),
      findsOneWidget,
    );
    expect(find.textContaining('Free cancel for'), findsNothing);
  });

  testWidgets('a cart with a chosen time promises the same thing', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: size,
      clock: () => clock,
    );
    viewModelOf(tester).setScheduledFor(slot);
    await tester.pumpAndSettle();
    await walkToPayment(tester, const Locale('en'));
    expect(
      find.text('Cancel free until the shop accepts'),
      findsOneWidget,
    );
    // the old scheduled line named a time; nothing here names one now
    expect(find.textContaining('minutes before'), findsNothing);
  });

  testWidgets('and says it in Arabic too', (tester) async {
    await pumpCart(
      tester,
      const Locale('ar'),
      empty: false,
      size: size,
      clock: () => clock,
    );
    viewModelOf(tester).setScheduledFor(slot);
    await tester.pumpAndSettle();
    await walkToPayment(tester, const Locale('ar'));
    expect(find.text('تقدر تلغي مجانًا لحد ما المحل يقبل'), findsOneWidget);
  });
}
