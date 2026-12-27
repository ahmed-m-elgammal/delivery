import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The checkout's free-cancel promise follows the chosen time.
///
/// A scheduled order stays free to cancel until scheduled_free_cancel_before_min
/// before the slot, whatever the shop has done with it (0352, 0360), so the
/// five-minute sentence would be a promise the server does not keep. The cart
/// draws the scheduled sentence when it could read that setting, the plain one
/// for an order for now, and nothing at all when the setting it needs is
/// missing - never the five-minute line over an order placed for 8:30 PM.
void main() {
  setUpAll(loadBrandFonts);

  const size = Size(1170, 4200);
  /// A slot is a slot only if it is after the clock the setter reads, so this
  /// file pins that clock instead of borrowing the wall clock: on 26 Dec a
  /// fixed 20:30 slot was refused at 20:30 and the cart drew the plain
  /// five-minute note. One instant for the drawing and the decision, and it
  /// cannot expire.
  final clock = DateTime(2026, 12, 26, 18, 7);
  final slot = DateTime(2026, 12, 26, 20, 30);

  CartViewModel viewModelOf(WidgetTester tester) =>
      tester.widget<CartScreen>(find.byType(CartScreen)).viewModel!;

  testWidgets('a cart for now keeps the five-minute window', (tester) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: size,
      onOpenLink: (_) {},
      clock: () => clock,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Free cancel for 5 minutes'), findsOneWidget);
    expect(find.textContaining('Free cancel until'), findsNothing);
  });

  testWidgets('a cart with a chosen time promises the window before it', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: size,
      onOpenLink: (_) {},
      clock: () => clock,
    );
    viewModelOf(tester).setScheduledFor(slot);
    await tester.pumpAndSettle();
    expect(find.textContaining('Free cancel until'), findsOneWidget);
    expect(find.textContaining('Free cancel for 5 minutes'), findsNothing);
  });

  testWidgets('and says it in Arabic too', (tester) async {
    await pumpCart(
      tester,
      const Locale('ar'),
      empty: false,
      size: size,
      onOpenLink: (_) {},
      clock: () => clock,
    );
    viewModelOf(tester).setScheduledFor(slot);
    await tester.pumpAndSettle();
    expect(find.textContaining('إلغاء مجاني لحد'), findsOneWidget);
  });
}
