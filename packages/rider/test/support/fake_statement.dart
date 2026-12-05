import 'package:rider/rider.dart';

/// A statement from a script: [first] answers the opening call, [more] answers
/// any call that carries a cursor. [failFirst] fails the opening call and
/// [failMore] fails a page, the two failures the screen has to tell apart.
class FakeStatement implements RiderStatementRepository {
  FakeStatement({required this.first, this.more, this.failFirst = false});

  RiderStatement first;
  RiderStatement? more;
  bool failFirst;

  /// Every cursor asked for, in order; null is the opening call.
  final calls = <int?>[];

  @override
  Future<RiderStatement> load({int limit = 20, int? before}) async {
    calls.add(before);
    if (before == null) {
      if (failFirst) throw Exception('offline');
      return first;
    }
    final page = more;
    if (page == null) throw Exception('offline');
    return page;
  }
}

RiderStatement statement({
  int balance = 0,
  int earned = 0,
  int collected = 0,
  int handedIn = 0,
  int paidOut = 0,
  List<RiderLedgerRow> rows = const [],
}) => RiderStatement(
  balancePiasters: balance,
  earnedPiasters: earned,
  collectedPiasters: collected,
  handedInPiasters: handedIn,
  paidOutPiasters: paidOut,
  rows: rows,
);

RiderLedgerRow ledgerRow({
  int id = 1,
  RiderLedgerKind kind = RiderLedgerKind.cashCollected,
  int amount = 1000,
  String? code,
  String? note,
  DateTime? at,
}) => RiderLedgerRow(
  id: id,
  kind: kind,
  amountPiasters: amount,
  orderCode: code,
  note: note,
  createdAt: at ?? DateTime(2026, 12, 5, 20, 30),
);

/// [count] cash rows, newest first, an hour apart, ids from [topId] down.
List<RiderLedgerRow> ledgerRows(int count, {int topId = 100}) => [
  for (var i = 0; i < count; i++)
    ledgerRow(
      id: topId - i,
      amount: 1000 + i,
      at: DateTime(2026, 12, 5, 20, 30).subtract(Duration(hours: i)),
    ),
];
