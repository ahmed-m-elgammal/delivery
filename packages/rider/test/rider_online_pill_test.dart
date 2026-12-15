import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_account.dart';
import 'support/fake_orders.dart';
import 'support/fake_shift.dart';

void main() {
  setUpAll(loadBrandFonts);

  FakeOrders orders({bool? active, List<Map<String, dynamic>>? list}) =>
      FakeOrders([payload(list ?? [], hasActivePart: active)]);

  testWidgets('offline to online is one tap with no dialog', (t) async {
    final a = FakeAccount();
    await pumpRider(t, riderHome(a, orders(active: false)));
    await t.tap(find.text('Offline'));
    await t.pump();
    expect(find.text('Go offline?'), findsNothing);
    expect(find.text('Online'), findsOneWidget);
    expect(a.onlineWrites, [true]);
  });

  testWidgets('the offline dialog changes nothing until Yes, take a break', (
    t,
  ) async {
    final a = FakeAccount(online: true);
    await pumpRider(t, riderHome(a, orders(active: false)));
    await t.tap(find.text('Online'));
    await t.pumpAndSettle();
    expect(find.text('Go offline?'), findsOneWidget);
    expect(a.onlineWrites, isEmpty);
    await t.tap(find.text('No, stay online'));
    await t.pumpAndSettle();
    expect(a.onlineWrites, isEmpty);
    expect(find.text('Online'), findsOneWidget);
    await t.tap(find.text('Online'));
    await t.pumpAndSettle();
    await t.tapAt(const Offset(2, 2));
    await t.pumpAndSettle();
    expect(a.onlineWrites, isEmpty);
    await t.tap(find.text('Online'));
    await t.pumpAndSettle();
    await t.tap(find.text('Yes, take a break'));
    await t.pumpAndSettle();
    expect(a.onlineWrites, [false]);
    expect(find.text('Offline'), findsOneWidget);
  });

  testWidgets(
    'with an unfinished order there is no dialog, the server answers',
    (t) async {
      final a = FakeAccount(online: true)
        ..nextWrite = const RiderRefusal(RiderRefusalCode.activePart);
      await pumpRider(t, riderHome(a, orders(active: true, list: [card()])));
      await t.tap(find.text('Online'));
      await t.pumpAndSettle();
      expect(find.text('Go offline?'), findsNothing);
      expect(
        find.text("You can't go offline while you have an unfinished order."),
        findsOneWidget,
      );
      expect(find.text('Online'), findsOneWidget);
      await t.tap(find.text('OK'));
      await t.pump();
      expect(find.textContaining("can't go offline"), findsNothing);
    },
  );

  testWidgets('a refusal for an order the list cannot show is explained', (
    t,
  ) async {
    final a = FakeAccount(online: true)
      ..nextWrite = const RiderRefusal(RiderRefusalCode.activePart);
    await pumpRider(t, riderHome(a, orders(active: true)));
    await t.tap(find.text('Online'));
    await t.pumpAndSettle();
    expect(find.text("One of your orders isn't in the list."), findsOneWidget);
  });

  testWidgets('no rider row shows its banner and the pill stays put', (
    t,
  ) async {
    final a = FakeAccount()
      ..nextWrite = const RiderRefusal(RiderRefusalCode.noRiderRow);
    await pumpRider(t, riderHome(a, orders(active: false)));
    await t.tap(find.text('Offline'));
    await t.pumpAndSettle();
    expect(
      find.text("Your account isn't set up as a rider yet."),
      findsOneWidget,
    );
    expect(find.text('Offline'), findsOneWidget);
  });

  testWidgets(
    'no riders row: the banner is there on load and there is no pill',
    (t) async {
      final a = FakeAccount();
      await pumpRider(
        t,
        riderHome(
          a,
          orders(active: false),
          shifts: FakeShifts(
            shift: FakeShifts.open(hasRiderRow: false, online: false),
          ),
        ),
      );
      expect(
        find.text("Your account isn't set up as a rider yet."),
        findsOneWidget,
      );
      expect(find.text('Offline'), findsNothing);
      expect(find.text('Online'), findsNothing);
      expect(a.onlineWrites, isEmpty);
    },
  );

  testWidgets('a failed write restores the pill with the retry line', (
    t,
  ) async {
    final a = FakeAccount()..nextWrite = Exception('offline');
    await pumpRider(t, riderHome(a, orders(active: false)));
    await t.tap(find.text('Offline'));
    await t.pumpAndSettle();
    expect(find.text("Didn't change. Try again."), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
  });

  testWidgets('a poll landing during a write cannot flip the pill back', (
    t,
  ) async {
    final a = FakeAccount()..gate = Completer<void>();
    await pumpRider(t, riderHome(a, orders(active: false)));
    await t.tap(find.text('Offline'));
    await t.pump();
    await t.pump(const Duration(seconds: 31)); // a poll lands mid-write
    a.gate!.complete();
    await t.pumpAndSettle();
    expect(find.text('Online'), findsOneWidget);
    await t.pump(const Duration(seconds: 31));
    expect(find.text('Online'), findsOneWidget);
  });

  testWidgets('without account services there is no pill and sign out stays', (
    t,
  ) async {
    await pumpRider(t, RiderHomeScreen(orders: orders(), onSignOut: () {}));
    expect(find.text('Offline'), findsNothing);
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.text('Account'), findsNothing);
  });

  testWidgets('the Account entry opens the profile with a back arrow', (
    t,
  ) async {
    await pumpRider(t, riderHome(FakeAccount(), orders(active: false)));
    expect(find.text('Sign out'), findsNothing);
    await t.tap(find.text('Account'));
    await t.pumpAndSettle();
    expect(find.text('My account'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
  });

  testWidgets('the pill stays when the orders read fails', (t) async {
    final a = FakeAccount(online: true);
    await pumpRider(t, riderHome(a, FakeOrders([Exception('offline')])));
    expect(find.text('Online'), findsOneWidget);
  });

  testWidgets('a failed presence read shows the unknown pill and a retry', (
    t,
  ) async {
    final shifts = _FlakyShifts();
    await pumpRider(
      t,
      riderHome(
        FakeAccount(online: true),
        orders(active: false),
        shifts: shifts,
      ),
    );
    expect(
      find.text("Couldn't check your status. Tap to try again"),
      findsOneWidget,
    );
    expect(find.text('Online'), findsNothing);
    shifts.failing = false;
    await t.tap(find.byIcon(Icons.cloud_off_rounded));
    await t.pumpAndSettle();
    expect(find.text('Online'), findsOneWidget);
  });
}

class _FlakyShifts extends FakeShifts {
  bool failing = true;

  @override
  Future<RiderShift> load() async {
    if (failing) throw Exception('offline');
    return shift;
  }
}
