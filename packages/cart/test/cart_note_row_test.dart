import 'package:cart/cart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The special request row shows the words the customer saved. It used to keep
/// the hint line until something unrelated rebuilt the screen, which read as if
/// the note had been lost.
void main() {
  setUpAll(loadBrandFonts);

  const phone = Size(1170, 2532);

  testWidgets('saving a note redraws the row with the words', (tester) async {
    final en = await CartLocalizations.delegate.load(const Locale('en'));
    await pumpCart(tester, const Locale('en'), empty: false, size: phone);

    expect(find.text(en.specialRequestSubtitle), findsOneWidget);

    final vm = tester.widget<CartScreen>(find.byType(CartScreen)).viewModel!;
    vm.setNote('Leave it at the door');
    await tester.pump();

    expect(find.text('Leave it at the door'), findsOneWidget);
    expect(find.text(en.specialRequestSubtitle), findsNothing);
  });

  testWidgets('the note sheet saves into the row through the real flow', (
    tester,
  ) async {
    final en = await CartLocalizations.delegate.load(const Locale('en'));
    await pumpCart(tester, const Locale('en'), empty: false, size: phone);

    // Clear all now sits above the list, so the note row starts under the
    // checkout bar on a short screen - visible to the finder, unreachable by a
    // tap. Scrolling the list up is what a customer does.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -240));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.specialRequestLabel));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AppTextField), 'Ring the bell');
    await tester.tap(find.text(en.specialRequestSave));
    await tester.pumpAndSettle();

    expect(find.text('Ring the bell'), findsOneWidget);
    expect(find.text(en.specialRequestSubtitle), findsNothing);
  });
}
