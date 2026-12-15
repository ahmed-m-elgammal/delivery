import 'dart:async';

import 'package:rider/rider.dart';

/// The scripted doubles the rider journey drives: a role check that always
/// approves, an empty order list, an account with no support number, a side
/// store in memory, and a ledger that answers the statement one page at a time.
/// They live here rather than in the journey file so that file stays under the
/// 350-line cap.

class JourneyAccess implements RiderAccessRepository {
  @override
  Future<RiderAccess> check({bool fresh = false}) async => RiderAccess.approved;
}

class JourneyOrders implements RiderOrdersRepository {
  @override
  Future<RiderOrdersSnapshot> load() async => RiderOrdersSnapshot(
    orders: const [],
    serverTime: DateTime.utc(2026, 12, 6),
  );
}

class JourneyAccount implements RiderAccountRepository {
  @override
  Future<RiderProfile> loadProfile() async =>
      const RiderProfile(name: 'QA Rider Ali', phone: '+201000000099');
  @override
  Future<bool> setOnline({required bool online}) async => online;
  @override
  Future<DateTime> requestDeletion() => throw StateError('not authorized');
  @override
  Future<RiderSupport> loadSupport() async => const RiderSupport();
}

/// No shift yet: the presence bar draws "Not on shift" from it, and it never
/// touches Supabase, which a widget test has no instance of.
class JourneyShifts implements RiderShiftRepository {
  @override
  Future<RiderShift> load() async => const RiderShift(
    isOpen: false,
    isOnline: false,
    hasRiderRow: true,
    orders: 0,
    collectedPiasters: 0,
    earnedPiasters: 0,
    netPiasters: 0,
    balancePiasters: 0,
  );
  @override
  Future<RiderShift> start() => load();
  @override
  Future<RiderShift> end() => load();
}

class JourneyStore implements RiderSideStore {
  RiderSide? value;
  @override
  Future<RiderSide?> read(String userId) async => value;
  @override
  Future<void> write(String userId, RiderSide side) async => value = side;
}

/// Scripted data, NOT a backend and NOT real authentication.
class JourneyLedger implements RiderStatementRepository {
  JourneyLedger(this.entries, {this.slow = false});
  final List<RiderLedgerRow> entries;
  final bool slow;
  final release = Completer<void>();
  int reads = 0;
  final cursors = <int?>[];
  @override
  Future<RiderStatement> load({int limit = 20, int? before}) async {
    reads++;
    cursors.add(before);
    if (slow) await release.future;
    final all = entries.fold<int>(0, (s, r) => s + r.amountPiasters);
    return RiderStatement(
      balancePiasters: all,
      earnedPiasters: 0,
      collectedPiasters: 0,
      handedInPiasters: 0,
      paidOutPiasters: 0,
      rows: entries
          .where((r) => before == null || r.id < before)
          .take(limit)
          .toList(),
    );
  }
}

List<RiderLedgerRow> journeyRows(String scenario) {
  final values = switch (scenario) {
    'empty' => <(int, RiderLedgerKind)>[],
    'one_delivery' => [
      (6250, RiderLedgerKind.cashCollected),
      (-1275, RiderLedgerKind.earning),
    ],
    'many' => [
      for (var i = 0; i < 35; i++)
        (1000 + i * 17, RiderLedgerKind.cashCollected),
    ],
    'reverse_settlement' => [
      (18750, RiderLedgerKind.paidOut),
      (-31750, RiderLedgerKind.earning),
      (4780, RiderLedgerKind.cashCollected),
      (3250, RiderLedgerKind.cashCollected),
    ],
    _ => throw StateError(scenario),
  };
  return [
    for (var i = 0; i < values.length; i++)
      RiderLedgerRow(
        id: values.length - i,
        kind: values[i].$2,
        amountPiasters: values[i].$1,
        createdAt: DateTime(2026, 12, 6, 8).subtract(Duration(minutes: i)),
      ),
  ];
}

