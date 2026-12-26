import 'package:cart/cart.dart';
import 'package:cart/src/presentation/checkout_schedule.dart';
import 'package:cart/src/presentation/widgets/schedule_choice.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';

/// The time row in the cart (0352, 0354).
///
/// The point of these tests is that the row has no rules of its own: the times
/// are the ones the server sent, the stepper cannot leave them, and when there
/// are none the customer is told rather than shown a number the phone invented.

/// The server, answering with a fixed list.
class _Slots implements ScheduleSlotSource {
  _Slots(this.slots);

  final List<DateTime> slots;
  int calls = 0;

  @override
  Future<List<DateTime>> scheduleSlots(List<String> vendorIds) async {
    calls++;
    return slots;
  }
}

/// A read that fails: no times, and the sheet says so.
class _Failing implements ScheduleSlotSource {
  @override
  Future<List<DateTime>> scheduleSlots(List<String> vendorIds) async =>
      throw StateError('offline');
}

void main() {
  // pinned, so the row's "in X minutes" is the same on every run. The date is
  // in the future on purpose: CheckoutSchedule refuses a slot that is not after
  // now(), so a pinned date the clock has already passed turns these red.
  final now = DateTime(2031, 12, 26, 18, 7);
  final slots = [
    DateTime(2031, 12, 26, 19, 0),
    DateTime(2031, 12, 26, 19, 30),
    DateTime(2031, 12, 26, 20, 0),
  ];

  Future<CheckoutSchedule> pumpRow(
    WidgetTester tester, {
    required ScheduleSlotSource? source,
    DateTime? chosen,
  }) async {
    final schedule = CheckoutSchedule(source: source, onChanged: () {});
    if (chosen != null) schedule.set(chosen);
    await tester.pumpWidget(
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
                schedule: schedule,
                clock: () => now,
                onOpen: () => schedule.load(const ['vendor-1']),
              ),
            ),
          ),
        ),
      ),
    );
    return schedule;
  }

  testWidgets('it says as soon as possible until a time is chosen', (
    tester,
  ) async {
    await pumpRow(tester, source: _Slots(slots));

    expect(find.text('As soon as possible'), findsOneWidget);
    expect(find.text(AppDateFormat.time(slots.first, 'en')), findsNothing);
  });

  testWidgets('a chosen time is what the row says, in the app clock format', (
    tester,
  ) async {
    await pumpRow(tester, source: _Slots(slots), chosen: slots[1]);

    // 7:30 PM, not a concatenated 19:30. The separator intl emits before PM is
    // a narrow no-break space (U+202F), not a plain space, so the literal here
    // carries it too - a plain space finds nothing and looks like a missing row.
    expect(find.text('7:30\u202fPM'), findsOneWidget);
    expect(find.text('19:30'), findsNothing);
    expect(find.text('As soon as possible'), findsNothing);
  });

  testWidgets('the sheet offers the times the server sent, and steps them', (
    tester,
  ) async {
    final schedule = await pumpRow(tester, source: _Slots(slots));
    await tester.tap(find.text('As soon as possible'));
    await tester.pumpAndSettle();

    // nothing chosen yet: minus has nowhere to go
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.remove_rounded),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.widgetWithIcon(IconButton, Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(schedule.slot, slots[0]);
    expect(find.text('in 53 minutes'), findsOneWidget);
    expect(find.text('by 7:00\u202fPM'), findsOneWidget);

    await tester.tap(find.widgetWithIcon(IconButton, Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(schedule.slot, slots[1]);

    // back to the first step, then back to "now"
    await tester.tap(find.widgetWithIcon(IconButton, Icons.remove_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithIcon(IconButton, Icons.remove_rounded));
    await tester.pumpAndSettle();
    expect(schedule.slot, isNull);
  });

  testWidgets('the plus stops at the last time the server sent', (
    tester,
  ) async {
    final schedule = await pumpRow(tester, source: _Slots(slots));
    await tester.tap(find.text('As soon as possible'));
    await tester.pumpAndSettle();
    for (var i = 0; i < slots.length; i++) {
      await tester.tap(find.widgetWithIcon(IconButton, Icons.add_rounded));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(schedule.slot, slots.last);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.add_rounded),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('no times to offer says so, and draws no stepper', (
    tester,
  ) async {
    await pumpRow(tester, source: _Slots(const []));
    await tester.tap(find.text('As soon as possible'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('schedule_unavailable')), findsOneWidget);
    expect(find.widgetWithIcon(IconButton, Icons.add_rounded), findsNothing);
  });

  testWidgets('a read that failed says so, and invents nothing', (
    tester,
  ) async {
    final schedule = await pumpRow(tester, source: _Failing());
    await tester.tap(find.text('As soon as possible'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('schedule_unavailable')), findsOneWidget);
    expect(schedule.slot, isNull);
    expect(schedule.failed, isTrue);
  });

  testWidgets('a time that is gone moves to the nearest one and says so', (
    tester,
  ) async {
    // the customer's 7pm is on offer, then it is not: the list now starts at
    // 7:30. It used to jump to the last slot of a seven-day list, silently.
    final schedule = await pumpRow(
      tester,
      source: _Slots(slots),
      chosen: slots[0],
    );
    await schedule.load(const ['vendor-1']);

    expect(schedule.slot, slots[0]);
    expect(schedule.moved, isFalse);

    final later = CheckoutSchedule(source: _Slots(slots.sublist(1)), onChanged: () {});
    later.set(slots[0]);
    await later.load(const ['vendor-1']);
    expect(later.slot, slots[1]);
    expect(later.moved, isTrue);
  });
}
