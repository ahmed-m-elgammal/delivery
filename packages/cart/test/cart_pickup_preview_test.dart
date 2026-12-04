import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The pickup state of checkout: the branch replaces the delivery address and
/// the delivery fee leaves the breakdown (rules-v1 section 9, 0045/0046).
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name,
    Size size,
  ) async {
    await pumpCart(tester, locale, empty: false, size: size, pickup: true);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('cart preview English, collecting from the branch', (
    tester,
  ) async {
    await preview(
      tester,
      const Locale('en'),
      'cart_pickup_en',
      const Size(1170, 4200),
    );
  });

  testWidgets('cart preview Arabic, collecting from the branch', (
    tester,
  ) async {
    await preview(
      tester,
      const Locale('ar'),
      'cart_pickup_ar',
      const Size(1170, 4200),
    );
  });
}
