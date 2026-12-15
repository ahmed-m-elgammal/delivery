import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_presence_view_model.dart';

import 'support/fake_account.dart';
import 'support/fake_orders.dart';
import 'support/fake_shift.dart';

void main() {
  RiderPresenceViewModel vm(
    FakeAccount a, {
    bool? unfinished = false,
    FakeShifts? shifts,
  }) => RiderPresenceViewModel(
    shifts: shifts ?? FakeShifts(shift: FakeShifts.open(online: a.online)),
    account: a,
    hasUnfinished: () => unfinished,
  );

  test('the pill is hidden until the server has answered', () async {
    final v = vm(FakeAccount(online: true));
    expect(v.online, isNull);
    await v.load();
    expect(v.online, isTrue);
  });

  test(
    'going online is one write and shows what the server accepted',
    () async {
      final a = FakeAccount();
      final v = vm(a);
      await v.load();
      await v.goOnline();
      expect(a.onlineWrites, [true]);
      expect(v.online, isTrue);
    },
  );

  test('a refusal keeps the state and carries the server code', () async {
    final a = FakeAccount(online: true)
      ..nextWrite = const RiderRefusal(RiderRefusalCode.activePart);
    final v = vm(a, unfinished: null);
    await v.load();
    await v.goOffline();
    expect(v.online, isTrue);
    expect(v.refusal, RiderRefusalCode.activePart);
  });

  test(
    'a refusal arrives even when the client saw no unfinished order',
    () async {
      final a = FakeAccount(online: true)
        ..nextWrite = const RiderRefusal(RiderRefusalCode.activePart);
      final v = vm(a, unfinished: false);
      await v.load();
      await v.goOffline();
      expect(v.refusal, RiderRefusalCode.activePart);
      expect(v.writeFailed, isFalse);
    },
  );

  test('a dropped connection restores the pill and says so', () async {
    final a = FakeAccount(online: true)..nextWrite = Exception('offline');
    final v = vm(a);
    await v.load();
    await v.goOffline();
    expect(v.online, isTrue);
    expect(v.writeFailed, isTrue);
    expect(v.refusal, isNull);
  });

  test('a second tap while a write is in flight does nothing', () async {
    final a = FakeAccount()..gate = Completer<void>();
    final v = vm(a);
    await v.load();
    final first = v.goOnline();
    await v.goOnline();
    expect(a.onlineWrites, [true]);
    a.gate!.complete();
    await first;
    expect(v.online, isTrue);
  });

  test(
    'going offline asks first unless an unfinished order is known',
    () async {
      final a = FakeAccount(online: true);
      for (final (unfinished, asks) in [
        (false, true),
        (null, true),
        (true, false),
      ]) {
        final v = vm(a, unfinished: unfinished);
        await v.load();
        expect(v.needsConfirmToGoOffline, asks, reason: '$unfinished');
      }
    },
  );

  group('the one unfinished definition', () {
    // Built directly: fromJson refuses a payload without has_active_part, so
    // the field-less snapshot below is one the app never gets from the wire.
    RiderOrdersSnapshot snap(List<Map<String, dynamic>> o, {bool? server}) =>
        RiderOrdersSnapshot(
          orders: [for (final j in o) RiderOrder.fromJson(j)],
          hasActivePart: server,
          serverTime: DateTime.utc(2026, 12, 5, 10),
        );

    test('the server answer wins, in both directions', () {
      expect(snap([card()], server: false).unfinished, isFalse);
      expect(snap([], server: true).unfinished, isTrue);
    });

    test(
      'a snapshot built without the field: an open order still proves it',
      () {
        expect(snap([card()]).unfinished, isTrue);
      },
    );

    test('a snapshot built without the field: an empty list is unknown, '
        'never false', () {
      expect(snap([]).unfinished, isNull);
    });
  });
}
