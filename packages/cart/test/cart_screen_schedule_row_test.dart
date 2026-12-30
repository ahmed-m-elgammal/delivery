import 'package:cart/src/presentation/widgets/cart_schedule_section.dart';
import 'package:cart/src/presentation/widgets/schedule_choice.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The cart asks when, not only what.
///
/// schedule_choice.dart survived a merge that removed the one line mounting it,
/// and its own tests kept passing because they pump the row on its own. A picker
/// that exists, is tested and is never shown is the shape both erased features
/// had on 27 Dec, and no test could tell. This is the test that can: it pumps
/// the cart screen and asks whether the row is on it.
void main() {
  setUpAll(loadBrandFonts);

  const size = Size(1170, 4200);
  final clock = DateTime(2026, 12, 26, 18, 7);

  testWidgets('the cart screen shows the row that asks when, English', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: size,
      clock: () => clock,
    );
    await tester.pumpAndSettle();
    // the time is chosen on the address step
    await tester.tap(find.text('Continue').first);
    await tester.pumpAndSettle();
    expect(find.byType(CartScheduleSection), findsOneWidget);
    expect(find.byType(ScheduleChoice), findsOneWidget);
    expect(find.text('When?'), findsOneWidget);
    // nothing chosen yet: the row offers the order for now
    expect(find.text('As soon as possible'), findsOneWidget);
  });

  testWidgets('and says it in Arabic', (tester) async {
    await pumpCart(
      tester,
      const Locale('ar'),
      empty: false,
      size: size,
      clock: () => clock,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('كمّل الطلب').first);
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleChoice), findsOneWidget);
    expect(find.text('متى؟'), findsOneWidget);
    expect(find.text('في أقرب وقت'), findsOneWidget);
  });
}
