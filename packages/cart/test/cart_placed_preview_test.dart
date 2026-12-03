import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// Order-placed success previews in both languages, phone and tablet
/// (Ali 52780749), driven through the real place-order flow.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> placedPreview(
    WidgetTester tester,
    Locale locale,
    String name, {
    Size size = const Size(1170, 2532),
  }) async {
    await pumpCart(tester, locale, empty: false, size: size, place: true);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('cart order-placed preview English', (tester) async {
    await placedPreview(tester, const Locale('en'), 'cart_placed_en');
  });

  testWidgets('cart order-placed preview Arabic', (tester) async {
    await placedPreview(tester, const Locale('ar'), 'cart_placed_ar');
  });

  testWidgets('cart order-placed preview English tablet', (tester) async {
    await placedPreview(
      tester,
      const Locale('en'),
      'cart_placed_tablet_en',
      size: const Size(2502, 2532),
    );
  });

  testWidgets('cart order-placed preview Arabic tablet', (tester) async {
    await placedPreview(
      tester,
      const Locale('ar'),
      'cart_placed_tablet_ar',
      size: const Size(2502, 2532),
    );
  });
}
