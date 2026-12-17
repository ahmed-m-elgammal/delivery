import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The line items sheet is not a snapshot: the stepper in it changes the cart,
/// the cart is priced again, and the sheet has to show the line and the total
/// the server now charges. A frozen sheet left the customer adding two of an
/// item and still reading one, with amounts the server had already replaced.
void main() {
  setUpAll(loadBrandFonts);

  const phone = Size(1170, 2532);

  testWidgets('two taps on the sheet move the line and the total', (
    tester,
  ) async {
    final en = await CartLocalizations.delegate.load(const Locale('en'));
    String money(int piasters) => en.moneyAmount(
      AppNumberFormat.egpFromPiasters(piasters, 'en'),
      en.currencyEgp,
    );

    await pumpCart(tester, const Locale('en'), empty: false, size: phone);
    await tester.tap(find.byIcon(Icons.info_outline_rounded));
    await tester.pumpAndSettle();

    final vm = tester.widget<CartScreen>(find.byType(CartScreen)).viewModel!;
    Finder inSheet(Finder finder) => find.descendant(
      of: find.byType(OrderSummarySheet),
      matching: finder,
    );

    // the fixture: a 70.00 line and a 25.00 line, and a 15.00 delivery fee
    expect(vm.summary.totalPiasters, 11000);
    expect(inSheet(find.text(money(7000))), findsOneWidget);
    expect(inSheet(find.text(money(11000))), findsOneWidget);

    // the first line's stepper, twice: 70.00 becomes 210.00 and the total
    // follows it to 250.00
    await tester.tap(inSheet(find.byIcon(Icons.add_rounded)).first);
    await tester.pumpAndSettle();
    await tester.tap(inSheet(find.byIcon(Icons.add_rounded)).first);
    await tester.pumpAndSettle();

    expect(vm.parts.first.lines.first.quantity, 3);
    expect(vm.summary.totalPiasters, 25000);
    // the sheet reads the new line and the new total, not the ones it opened
    // with
    expect(inSheet(find.text(money(7000))), findsNothing);
    expect(inSheet(find.text(money(11000))), findsNothing);
    expect(inSheet(find.text(money(21000))), findsOneWidget);
    expect(inSheet(find.text(money(25000))), findsOneWidget);
    // and the count on the stepper moved with them
    expect(inSheet(find.text('3')), findsOneWidget);
  });

  testWidgets('the sheet says so when the cart has nothing left in it', (
    tester,
  ) async {
    final en = await CartLocalizations.delegate.load(const Locale('en'));

    await pumpCart(tester, const Locale('en'), empty: false, size: phone);
    await tester.tap(find.byIcon(Icons.info_outline_rounded));
    await tester.pumpAndSettle();

    final vm = tester.widget<CartScreen>(find.byType(CartScreen)).viewModel!;
    final vendor = vm.parts.first.vendor.id;
    // both lines go, so the sheet has nothing left to list
    for (final line in [...vm.parts.first.lines]) {
      vm.setQuantity(vendor, line.key, 0);
    }
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(OrderSummarySheet),
        matching: find.text(en.emptyCartMessage),
      ),
      findsOneWidget,
    );
  });
}
