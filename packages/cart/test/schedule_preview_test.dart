import 'package:cart/cart.dart';
import 'package:cart/src/presentation/widgets/schedule_choice.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The time row once a slot is chosen, and the sheet that chooses it (0345),
/// in both languages, at the same phone width and brand fonts as the other
/// previews. These are the screenshots sent for review.
void main() {
  setUpAll(loadBrandFonts);

  const size = Size(1170, 4200);
  final slot = DateTime(2026, 12, 26, 20, 30);

  CartViewModel viewModelOf(WidgetTester tester) =>
      tester.widget<CartScreen>(find.byType(CartScreen)).viewModel!;

  testWidgets('cart with a slot chosen, English', (tester) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: size,
      onOpenLink: (_) {},
    );
    viewModelOf(tester).setScheduledFor(slot);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/cart_slot_en.png'),
    );
  });

  testWidgets('cart with a slot chosen, Arabic', (tester) async {
    await pumpCart(
      tester,
      const Locale('ar'),
      empty: false,
      size: size,
      onOpenLink: (_) {},
    );
    viewModelOf(tester).setScheduledFor(slot);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/cart_slot_ar.png'),
    );
  });

  Future<void> sheet(WidgetTester tester, Locale locale, String name) async {
    await pumpCart(
      tester,
      locale,
      empty: false,
      size: size,
      onOpenLink: (_) {},
    );
    // the chip on the right of the row is what opens the sheet
    await tester.tap(
      find.descendant(
        of: find.byType(ScheduleChoice),
        matching: find.byType(AppChip),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('the slot sheet open, English', (tester) async {
    await sheet(tester, const Locale('en'), 'cart_slot_sheet_en');
  });

  testWidgets('the slot sheet open, Arabic', (tester) async {
    await sheet(tester, const Locale('ar'), 'cart_slot_sheet_ar');
  });
}
