import 'package:cart/src/presentation/widgets/schedule_choice.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cart/cart.dart';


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

  testWidgets('the sheet steps in half hours from the floor and hands one back', (
    tester,
  ) async {
    DateTime? chosen;
    await pumpRow(tester, slot: null, onChanged: (slot) => chosen = slot);

    await tester.tap(find.text('As soon as possible'));
    await tester.pumpAndSettle();

    // the default state is still as soon as possible, and minus cannot go
    // earlier than it
    expect(find.text('As soon as possible'), findsNWidgets(2));
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.remove_rounded),
          )
          .onPressed,
      isNull,
    );

    // one step from the floor: 18:07 plus 30 minutes rounds up to 19:00
    await tester.tap(find.widgetWithIcon(IconButton, Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(find.text('in 30 minutes'), findsOneWidget);
    expect(find.text('by 7:00 PM'), findsOneWidget);
    expect(chosen, DateTime(2026, 12, 26, 19, 0));

    // and the next step
    await tester.tap(find.widgetWithIcon(IconButton, Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(find.text('in 1 hour'), findsOneWidget);
    expect(chosen, DateTime(2026, 12, 26, 19, 30));

    // back down to the floor, then back to as soon as possible
    await tester.tap(find.widgetWithIcon(IconButton, Icons.remove_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithIcon(IconButton, Icons.remove_rounded));
    await tester.pumpAndSettle();
    expect(chosen, isNull);
    expect(find.text('As soon as possible'), findsNWidgets(2));
  });

  testWidgets('the plus stops at the window the server takes', (tester) async {
    await pumpRow(tester, slot: null, onChanged: (_) {});
    await tester.tap(find.text('As soon as possible'));
    await tester.pumpAndSettle();

    // seven days of half hours from the floor
    for (var i = 0; i < 400; i++) {
      final plus = find.widgetWithIcon(IconButton, Icons.add_rounded);
      if (tester.widget<IconButton>(plus).onPressed == null) break;
      await tester.tap(plus);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.add_rounded),
          )
          .onPressed,
      isNull,
    );
    expect(find.textContaining('days'), findsOneWidget);
  });

  testWidgets('a chosen slot is what the sheet opens on', (tester) async {
    await pumpRow(
      tester,
      slot: DateTime(2026, 12, 26, 20, 30),
      onChanged: (_) {},
    );
    await tester.tap(find.text('20:30'));
    await tester.pumpAndSettle();
    // not a blank control: the value and the clock time are there
    expect(find.text('in 2 hours'), findsOneWidget);
    expect(find.text('by 8:30 PM'), findsOneWidget);
  });
}
