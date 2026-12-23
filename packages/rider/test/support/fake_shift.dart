import 'dart:async';

import 'package:rider/rider.dart';

/// The rider's shift from a script. [nextWrite] is what the next start or end
/// does: null accepts, a [RiderRefusal] refuses, anything else fails like a
/// dropped connection. [gate], when set, holds a write until the test completes
/// it, so an optimistic flip and an accepted write cannot look the same.
class FakeShifts implements RiderShiftRepository {
  FakeShifts({RiderShift? shift}) : shift = shift ?? open();

  /// What the next read answers, and what an accepted write answers with.
  RiderShift shift;

  Object? nextWrite;
  Completer<void>? gate;
  int loads = 0;
  int starts = 0;
  int ends = 0;

  @override
  Future<RiderShift> load() async {
    loads++;
    return shift;
  }

  @override
  Future<RiderShift> start() async {
    starts++;
    return _write();
  }

  @override
  Future<RiderShift> end() async {
    ends++;
    return _write();
  }

  Future<RiderShift> _write() async {
    await gate?.future;
    final fail = nextWrite;
    if (fail != null) throw fail;
    return shift;
  }

  /// A running shift: the payload `rider_start_shift` and the open read answer
  /// with.
  static RiderShift open({
    bool online = true,
    bool hasRiderRow = true,
    int orders = 0,
    int collected = 0,
    int earned = 0,
    int balance = 0,
    DateTime? startedAt,
  }) => RiderShift(
    shiftId: 'shift-1',
    startedAt: startedAt ?? DateTime.utc(2026, 12, 15, 7, 12),
    isOpen: true,
    isOnline: online,
    hasRiderRow: hasRiderRow,
    orders: orders,
    collectedPiasters: collected,
    earnedPiasters: earned,
    netPiasters: collected - earned,
    balancePiasters: balance,
  );

  /// A rider who has never started a shift: a payload with no shift id.
  static RiderShift none({bool hasRiderRow = true, int balance = 0}) =>
      RiderShift(
        isOpen: false,
        isOnline: false,
        hasRiderRow: hasRiderRow,
        orders: 0,
        collectedPiasters: 0,
        earnedPiasters: 0,
        netPiasters: 0,
        balancePiasters: balance,
      );

  /// A closed shift, as `rider_end_shift` answers with it, and as the read
  /// answers once the counter has settled it (0237): [settled] is the amount
  /// the settlement recorded, positive for cash handed in and negative for a
  /// payout, and null while the period is still unsettled.
  static RiderShift closed({
    int orders = 0,
    int collected = 0,
    int earned = 0,
    int balance = 0,
    DateTime? startedAt,
    DateTime? endedAt,
    int? settled,
  }) => RiderShift(
    shiftId: 'shift-1',
    startedAt: startedAt ?? DateTime.utc(2026, 12, 15, 7, 12),
    endedAt: endedAt ?? DateTime.utc(2026, 12, 15, 15, 40),
    isOpen: false,
    isOnline: false,
    hasRiderRow: true,
    orders: orders,
    collectedPiasters: collected,
    earnedPiasters: earned,
    netPiasters: collected - earned,
    balancePiasters: balance,
    settlementId: settled == null ? null : 'settle-1',
    settledAt: settled == null ? null : DateTime.utc(2026, 12, 15, 17, 5),
    settledPiasters: settled,
  );
}
