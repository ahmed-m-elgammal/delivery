import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_shift_view_model.dart';

import 'support/fake_shift.dart';
import 'support/rider_wire_payloads.dart';

void main() {
  RiderShiftViewModel vm(FakeShifts shifts) =>
      RiderShiftViewModel(shifts: shifts);

  test('a read answers with the shift and its figures', () async {
    final v = vm(
      FakeShifts(
        shift: FakeShifts.open(
          orders: 3,
          collected: 12400,
          earned: 2500,
          balance: 9900,
        ),
      ),
    );
    expect(v.status, RiderShiftStatus.loading);
    await v.load();
    expect(v.status, RiderShiftStatus.ready);
    expect(v.shift!.orders, 3);
    expect(v.shift!.collectedPiasters, 12400);
    expect(v.shift!.earnedPiasters, 2500);
    expect(v.shift!.balancePiasters, 9900);
    expect(v.ended, isFalse);
  });

  test('a failed first read is an error, not a zeroed shift', () async {
    final v = vm(_FailingShifts());
    await v.load();
    expect(v.status, RiderShiftStatus.error);
    expect(v.shift, isNull);
  });

  test('a failed re-read keeps the payload already on screen', () async {
    final shifts = _FailingShifts()
      ..failing = false
      ..shift = FakeShifts.open(collected: 500);
    final v = vm(shifts);
    await v.load();
    shifts.failing = true;
    await v.load();
    expect(v.status, RiderShiftStatus.ready);
    expect(v.shift!.collectedPiasters, 500);
  });

  test(
    'the end answers with the closing payload and the screen shows it',
    () async {
      final shifts = FakeShifts(
        shift: FakeShifts.open(collected: 12400, earned: 2500),
      );
      final v = vm(shifts);
      await v.load();
      shifts.shift = FakeShifts.closed(collected: 12400, earned: 2500);
      expect(await v.end(), isTrue);
      expect(shifts.ends, 1);
      expect(v.ended, isTrue);
      expect(v.shift!.isOpen, isFalse);
      expect(v.shift!.collectedPiasters, 12400);
    },
  );

  test(
    'an end the server refuses keeps the running shift and the code',
    () async {
      final shifts = FakeShifts()
        ..nextWrite = const RiderRefusal(RiderRefusalCode.activePart);
      final v = vm(shifts);
      await v.load();
      expect(await v.end(), isFalse);
      expect(v.ended, isFalse);
      expect(v.refusal, RiderRefusalCode.activePart);
      expect(v.writeFailed, isFalse);
      expect(v.shift!.isOpen, isTrue);
    },
  );

  test('an end that fails without a refusal says it did not change', () async {
    final shifts = FakeShifts()..nextWrite = Exception('offline');
    final v = vm(shifts);
    await v.load();
    expect(await v.end(), isFalse);
    expect(v.writeFailed, isTrue);
    expect(v.refusal, isNull);
    expect(v.ended, isFalse);
  });

  test('a second tap while the end is in flight does nothing', () async {
    final shifts = FakeShifts()..gate = Completer<void>();
    final v = vm(shifts);
    await v.load();
    final first = v.end();
    expect(await v.end(), isFalse);
    expect(shifts.ends, 1);
    shifts.gate!.complete();
    expect(await first, isTrue);
  });

  test('the notice clears and the shift stays', () async {
    final shifts = FakeShifts()
      ..nextWrite = const RiderRefusal(RiderRefusalCode.noOpenShift);
    final v = vm(shifts);
    await v.load();
    await v.end();
    expect(v.refusal, RiderRefusalCode.noOpenShift);
    v.clearNotice();
    expect(v.refusal, isNull);
    expect(v.shift, isNotNull);
  });

  test('the recorded payload parses into every field the screen prints', () {
    // the one gate on RiderShift.fromJson: the fixture's keys are the keys the
    // migration builds (tools/check_client_fixtures.py), so a renamed field
    // fails here rather than on a phone
    final shift = RiderShift.fromJson(
      (jsonDecode(riderShiftPayload) as Map).cast<String, dynamic>(),
    );
    expect(shift.hasShift, isTrue);
    expect(shift.isOpen, isTrue);
    expect(shift.isOnline, isTrue);
    expect(shift.hasRiderRow, isTrue);
    expect(shift.orders, 3);
    expect(shift.collectedPiasters, 12400);
    expect(shift.earnedPiasters, 2500);
    expect(shift.netPiasters, 9900);
    expect(shift.balancePiasters, 9900);
    expect(shift.startedAt, isNotNull);
    expect(shift.endedAt, isNull);
  });

  test('the duration is two times the server sent, never negative', () {
    final shift = FakeShifts.open(startedAt: DateTime.utc(2026, 12, 15, 7));
    expect(
      shift.durationAsOf(DateTime.utc(2026, 12, 15, 13, 30)),
      const Duration(hours: 6, minutes: 30),
    );
    expect(
      shift.durationAsOf(DateTime.utc(2026, 12, 15, 6)),
      Duration.zero,
      reason: 'a phone clock behind the server cannot make a shift negative',
    );
    expect(FakeShifts.none().durationAsOf(DateTime.utc(2026, 12, 15)), isNull);
  });
}

class _FailingShifts extends FakeShifts {
  bool failing = true;

  @override
  Future<RiderShift> load() async {
    if (failing) throw Exception('offline');
    return shift;
  }
}
