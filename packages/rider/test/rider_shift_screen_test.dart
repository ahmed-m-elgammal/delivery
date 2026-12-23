import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_shift.dart';

/// The "This shift" screen and its end dialog, in both languages. The figures
/// are the fake's, so every number below is the one the server would have sent:
/// the screen prints them and derives nothing.
void main() {
  setUpAll(loadBrandFonts);

  /// One figure of the three, by the key the screen puts on it: the words
  /// around them repeat across the screen, the figures are the answer.
  String figure(WidgetTester t, String key) =>
      t.widget<Text>(find.byKey(Key(key))).data!;

  testWidgets('the period, the three figures, the balance and the end', (
    t,
  ) async {
    final shifts = FakeShifts(
      shift: FakeShifts.open(
        orders: 3,
        collected: 12400,
        earned: 2500,
        balance: 9900,
      ),
    );
    await pumpRider(t, RiderShiftScreen(shifts: shifts, onOpenMoney: () {}));
    expect(find.text('This shift'), findsOneWidget);
    final period = t
        .widget<Text>(find.byKey(const Key('rider_shift_period')))
        .data!;
    expect(period, contains('7:12'));
    expect(period, contains('to now'));
    expect(find.text('Deliveries'), findsOneWidget);
    expect(figure(t, 'rider_shift_orders'), '3');
    expect(find.text('Collected'), findsOneWidget);
    expect(figure(t, 'rider_shift_collected'), '124 EGP');
    expect(find.text('Earned'), findsOneWidget);
    expect(figure(t, 'rider_shift_earned'), '25 EGP');
    expect(
      t.widget<Text>(find.byKey(const Key('rider_done_balance'))).data,
      '99',
      reason: 'the balance, in the money tab own header',
    );
    expect(find.text('Open my money'), findsOneWidget);
    expect(find.text('End shift'), findsOneWidget);
  });

  testWidgets('ending asks first and names the cash; Stay changes nothing', (
    t,
  ) async {
    final shifts = FakeShifts(shift: FakeShifts.open(collected: 12400));
    await pumpRider(t, RiderShiftScreen(shifts: shifts));
    await t.tap(find.text('End shift'));
    await t.pumpAndSettle();
    expect(find.text('End your shift?'), findsOneWidget);
    expect(
      find.textContaining('You collected 124 EGP in cash on this shift'),
      findsOneWidget,
    );
    await t.tap(find.text('Stay on shift'));
    await t.pumpAndSettle();
    expect(shifts.ends, 0);
    expect(find.text('This shift'), findsOneWidget);
  });

  testWidgets('the outlined End shift closes it and shows the closing state', (
    t,
  ) async {
    final shifts = FakeShifts(shift: FakeShifts.open(collected: 12400));
    await pumpRider(t, RiderShiftScreen(shifts: shifts));
    await t.tap(find.text('End shift'));
    await t.pumpAndSettle();
    shifts.shift = FakeShifts.closed(collected: 12400);
    await t.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('End shift'),
      ),
    );
    await t.pumpAndSettle();
    expect(shifts.ends, 1);
    expect(find.textContaining('Shift ended'), findsWidgets);
    expect(
      find.text('Shift ended. Cash you collected: 124 EGP'),
      findsOneWidget,
    );
    expect(
      find.text('End shift'),
      findsNothing,
      reason: 'a shift that ended cannot be ended again from here',
    );
  });

  testWidgets('a period the server has closed draws closed, with no End shift', (
    t,
  ) async {
    // Loaded fresh, not ended on this screen: the view model's own flag is
    // false and only the payload says so. The screen must not offer an end that
    // the server answers rider:no_open_shift, nor call the period "to now".
    final shifts = FakeShifts(shift: FakeShifts.closed(collected: 12400));
    await pumpRider(t, RiderShiftScreen(shifts: shifts));
    final period = t
        .widget<Text>(find.byKey(const Key('rider_shift_period')))
        .data!;
    expect(period, contains('ended'));
    expect(period, isNot(contains('to now')));
    expect(find.text('End shift'), findsNothing);
    expect(
      t.widget<Text>(find.byKey(const Key('rider_shift_closing'))).data,
      contains('124'),
    );
  });

  testWidgets('a settled shift says so, at the amount the counter recorded', (
    t,
  ) async {
    // 0237: the hand-in used to be a row in the ledger he had to find. The
    // shift now carries its settlement, so the closed period reads settled at
    // the amount recorded, not at what it collected.
    final shifts = FakeShifts(
      shift: FakeShifts.closed(collected: 12400, settled: 9900),
    );
    await pumpRider(t, RiderShiftScreen(shifts: shifts));
    final line = t
        .widget<Text>(find.byKey(const Key('rider_shift_settled')))
        .data!;
    expect(line, contains('Settled'));
    expect(line, contains('99'));
    expect(find.byKey(const Key('rider_shift_closing')), findsNothing);
  });

  testWidgets('a refusal from the server is shown in its own words', (t) async {
    final shifts = FakeShifts()
      ..nextWrite = const RiderRefusal(RiderRefusalCode.activePart);
    await pumpRider(t, RiderShiftScreen(shifts: shifts));
    await t.tap(find.text('End shift'));
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('End shift'),
      ),
    );
    await t.pumpAndSettle();
    expect(
      find.text("You can't end your shift while you have an unfinished order."),
      findsOneWidget,
    );
    expect(find.text('This shift'), findsOneWidget);
  });

  testWidgets('Arabic: the same screen in the app\'s own words', (t) async {
    final shifts = FakeShifts(
      shift: FakeShifts.open(
        orders: 3,
        collected: 12400,
        earned: 2500,
        balance: 9900,
      ),
    );
    await pumpRider(
      t,
      RiderShiftScreen(shifts: shifts, onOpenMoney: () {}),
      locale: const Locale('ar'),
    );
    expect(find.text('الوردية دي'), findsOneWidget);
    expect(find.text('توصيلات'), findsOneWidget);
    expect(find.text('حصّلت'), findsOneWidget);
    expect(find.text('كسبت'), findsOneWidget);
    expect(figure(t, 'rider_shift_collected'), '124 جنيه');
    expect(find.text('افتح فلوسي'), findsOneWidget);
    expect(find.text('خلّص الوردية'), findsOneWidget);
  });

  testWidgets('Arabic: the end dialog names the cash', (t) async {
    final shifts = FakeShifts(shift: FakeShifts.open(collected: 12400));
    await pumpRider(
      t,
      RiderShiftScreen(shifts: shifts),
      locale: const Locale('ar'),
    );
    await t.tap(find.text('خلّص الوردية'));
    await t.pumpAndSettle();
    expect(find.text('تخلّص الوردية؟'), findsOneWidget);
    expect(
      find.textContaining('حصّلت 124 جنيه كاش في الوردية دي'),
      findsOneWidget,
    );
    expect(find.text('لأ، كمّل'), findsOneWidget);
  });
}
