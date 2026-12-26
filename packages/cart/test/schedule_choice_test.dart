import 'package:cart/src/presentation/widgets/schedule_choice.dart';
import 'package:flutter/material.dart' hide Material;
import 'package:material_ui/material_ui.dart' show Material;
import 'package:flutter_test/flutter_test.dart';
import 'package:cart/cart.dart';

import 'cart_test_pump.dart';

/// The time row in the cart (0345): it says "as soon as possible" until a slot
/// is chosen, the sheet offers half-hour slots from the floor, and choosing one
/// hands the time back.
void main() {
  final clock = DateTime(2026, 12, 26, 18, 7);

  Future<void> pumpRow(
    WidgetTester tester, {
    required DateTime? slot,
    required ValueChanged<DateTime?> onChanged,
  }) => tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [
        ...CartLocalizations.localizationsDelegates,
      ],
      supportedLocales: CartLocalizations.supportedLocales,
      home: Scaffold(
        body: Material(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ScheduleChoice(
              slot: slot,
              onChanged: onChanged,
              clock: () => clock,
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('it says as soon as possible until a slot is chosen', (
    tester,
  ) async {
    await pumpRow(tester, slot: null, onChanged: (_) {});

    expect(find.text('As soon as possible'), findsOneWidget);
    expect(find.text('19:00'), findsNothing);
  });

  testWidgets('a chosen slot is what the row says', (tester) async {
    await pumpRow(
      tester,
      slot: DateTime(2026, 12, 26, 20, 30),
      onChanged: (_) {},
    );

    expect(find.text('20:30'), findsOneWidget);
    expect(find.text('As soon as possible'), findsNothing);
  });

  testWidgets('the sheet offers the half-hour slots and hands one back', (
    tester,
  ) async {
    DateTime? chosen;
    await pumpRow(tester, slot: null, onChanged: (slot) => chosen = slot);

    await tester.tap(find.text('As soon as possible'));
    await tester.pumpAndSettle();

    // 18:07 plus the 30 minute floor rounds up to 19:00
    expect(find.text('19:00'), findsOneWidget);
    expect(find.text('19:30'), findsOneWidget);

    await tester.tap(find.text('19:30'));
    await tester.pumpAndSettle();

    expect(chosen, DateTime(2026, 12, 26, 19, 30));
  });

  testWidgets('choosing as soon as possible clears the slot', (tester) async {
    DateTime? chosen = DateTime(2026, 12, 26, 19, 30);
    await pumpRow(
      tester,
      slot: DateTime(2026, 12, 26, 19, 30),
      onChanged: (slot) => chosen = slot,
    );

    await tester.tap(find.text('19:30'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('As soon as possible').last);
    await tester.pumpAndSettle();

    expect(chosen, isNull);
  });
}
