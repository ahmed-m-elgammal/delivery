import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/l10n/rider_localizations_ar.dart';
import 'package:rider/l10n/rider_localizations_en.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_account.dart';
import 'support/fake_orders.dart';
import 'support/fake_shift.dart';

/// The presence control's two states, in both languages: no shift is "Not on
/// shift" and the one action, a running shift is the pill and its period. The
/// designer's rule (15 Dec 2026): Online and Offline are never shown before a
/// shift exists, because neither is true yet.
void main() {
  setUpAll(loadBrandFonts);

  FakeOrders orders() => FakeOrders([payload([], hasActivePart: false)]);

  testWidgets('no shift: Not on shift and Start shift, and no pill at all', (
    t,
  ) async {
    final shifts = FakeShifts(shift: FakeShifts.none());
    await pumpRider(t, riderHome(FakeAccount(), orders(), shifts: shifts));
    expect(find.text('Not on shift'), findsOneWidget);
    expect(find.text('Start shift'), findsOneWidget);
    expect(find.text('Online'), findsNothing);
    expect(find.text('Offline'), findsNothing);
  });

  testWidgets('starting a shift turns the line into the pill and the period', (
    t,
  ) async {
    final shifts = FakeShifts(shift: FakeShifts.none());
    await pumpRider(t, riderHome(FakeAccount(), orders(), shifts: shifts));
    shifts.shift = FakeShifts.open(online: true);
    await t.tap(find.text('Start shift'));
    await t.pumpAndSettle();
    expect(shifts.starts, 1);
    expect(find.text('Not on shift'), findsNothing);
    expect(find.text('Online'), findsOneWidget);
    expect(find.textContaining('On shift since'), findsOneWidget);
  });

  testWidgets('a refused start shows the server sentence and changes nothing', (
    t,
  ) async {
    final shifts = FakeShifts(shift: FakeShifts.none())
      ..nextWrite = const RiderRefusal(RiderRefusalCode.noRiderRow);
    await pumpRider(t, riderHome(FakeAccount(), orders(), shifts: shifts));
    await t.tap(find.text('Start shift'));
    await t.pumpAndSettle();
    expect(
      find.text("Your account isn't set up as a rider yet."),
      findsOneWidget,
    );
    expect(find.text('Not on shift'), findsOneWidget);
  });

  testWidgets('the period opens the shift screen, which reads on open', (
    t,
  ) async {
    final shifts = FakeShifts();
    await pumpRider(
      t,
      riderHome(FakeAccount(online: true), orders(), shifts: shifts),
    );
    final before = shifts.loads;
    await t.tap(find.textContaining('On shift since'));
    await t.pumpAndSettle();
    expect(find.text('This shift'), findsOneWidget);
    expect(shifts.loads, before + 1, reason: 'the screen reads on open');
  });

  testWidgets('Arabic: not on shift, and the action that starts one', (
    t,
  ) async {
    await pumpRider(
      t,
      riderHome(
        FakeAccount(),
        orders(),
        shifts: FakeShifts(shift: FakeShifts.none()),
      ),
      locale: const Locale('ar'),
    );
    expect(find.text('مش في وردية'), findsOneWidget);
    expect(find.text('ابدأ وردية'), findsOneWidget);
    expect(find.text('شغّال'), findsNothing);
  });

  testWidgets('Arabic: on shift, the caption says since when', (t) async {
    await pumpRider(
      t,
      riderHome(FakeAccount(online: true), orders(), shifts: FakeShifts()),
      locale: const Locale('ar'),
    );
    expect(find.text('شغّال'), findsOneWidget);
    expect(find.textContaining('في وردية من'), findsOneWidget);
  });

  testWidgets('a closed period is Not on shift, never the old caption', (
    t,
  ) async {
    // every rider lands here after their first end: the payload still carries
    // the last period, so the bar must read is_open and not "there is a row"
    await pumpRider(
      t,
      riderHome(
        FakeAccount(),
        orders(),
        shifts: FakeShifts(shift: FakeShifts.closed(collected: 12400)),
      ),
    );
    expect(find.text('Not on shift'), findsOneWidget);
    expect(find.text('Start shift'), findsOneWidget);
    expect(find.textContaining('On shift since'), findsNothing);
    expect(find.text('Online'), findsNothing);
    expect(find.text('Offline'), findsNothing);
  });

  test('the pool line asks for a shift, not for going online', () {
    // the word changed with the model: there is no "go online" before a shift
    // exists, so the line that told a rider to go online asks for the shift
    expect(
      RiderLocalizationsEn().riderPoolOffline,
      'Start a shift to see open orders',
    );
    expect(
      RiderLocalizationsAr().riderPoolOffline,
      'ابدأ وردية عشان تشوف الطلبات المتاحة',
    );
  });
}
