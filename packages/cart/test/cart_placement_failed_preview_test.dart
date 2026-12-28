import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// Placement-failure inline error previews (reviewer N7 on PR #48):
/// the cart stays editable with the error above the Place order
/// button. EN and AR, phone and tablet (Ali 52780749).
void main() {
  setUpAll(loadBrandFonts);

  Future<void> failedPreview(
    WidgetTester tester,
    Locale locale,
    String name, {
    Size size = const Size(1170, 4200),
  }) async {
    await pumpCart(
      tester,
      locale,
      empty: false,
      size: size,
      place: true,
      failPlacement: true,
    );
    // the refusal is drawn above the confirm
    await walkToPayment(tester, locale);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('cart placement failed English', (tester) async {
    await failedPreview(tester, const Locale('en'), 'cart_failed_en');
  });

  testWidgets('the refusal says itself to a screen reader', (tester) async {
    await failedPreview(tester, const Locale('en'), 'cart_failed_en');
    // the refusal is drawn above the confirm, on the last step
    await walkToPayment(tester, const Locale('en'));
    // the message appears above the button that was just pressed, so a
    // customer focused there hears nothing unless the message is a live region
    final refusal = find.byWidgetPredicate(
      (widget) => widget is Semantics && (widget.properties.liveRegion ?? false),
    );
    expect(refusal, findsOneWidget);
    final handle = tester.ensureSemantics();
    expect(
      tester
          .getSemantics(find.descendant(of: refusal, matching: find.byType(Text)))
          .getSemanticsData()
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
    handle.dispose();
  });

  testWidgets('cart placement failed Arabic', (tester) async {
    await failedPreview(tester, const Locale('ar'), 'cart_failed_ar');
  });

  testWidgets('cart placement failed English tablet', (tester) async {
    await failedPreview(
      tester,
      const Locale('en'),
      'cart_failed_tablet_en',
      size: const Size(2502, 4200),
    );
  });

  testWidgets('cart placement failed Arabic tablet', (tester) async {
    await failedPreview(
      tester,
      const Locale('ar'),
      'cart_failed_tablet_ar',
      size: const Size(2502, 4200),
    );
  });
}
