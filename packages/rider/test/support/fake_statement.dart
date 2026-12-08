import 'package:rider/rider.dart';

/// A statement from a script: [first] answers the opening call, [more] answers
/// any call that carries a cursor. [failFirst] fails the opening call,
/// [failRefresh] fails every opening call after the first, and [more] being
/// null fails a page: the three failures the screen has to tell apart.
class FakeStatement implements RiderStatementRepository {
  FakeStatement({
    required this.first,
    this.more,
    this.failFirst = false,
    this.failRefresh = false,
  });

  RiderStatement first;
  RiderStatement? more;
  bool failFirst;

  /// The first read works and every refresh after it fails, which is the stale
  /// state: data on screen that may be out of date.
  bool failRefresh;

  int _opens = 0;

  /// Every cursor asked for, in order; null is the opening call.
  final calls = <int?>[];

  @override
  Future<RiderStatement> load({int limit = 20, int? before}) async {
    calls.add(before);
    if (before == null) {
      _opens++;
      if (failFirst) throw Exception('offline');
      if (failRefresh && _opens > 1) throw Exception('offline');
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

/// One row as the server sends it. [collected], [earned], [net] and [endedAt]
/// are the order's own figures (0147) and ride on every row of that order; they
/// are null on a row that belongs to no order, which is what a hand-in, a
/// credit or a payout is. [at] is when the row was written, which is what a row
/// with no order is dated by.
RiderLedgerRow ledgerRow({
  int id = 1,
  RiderLedgerKind kind = RiderLedgerKind.cashCollected,
  int amount = 1000,
  String? code,
  String? orderId,
  String? note,
  DateTime? at,
  int? collected,
  int? earned,
  int? net,
  DateTime? endedAt,
}) => RiderLedgerRow(
  id: id,
  kind: kind,
  amountPiasters: amount,
  orderCode: code,
  note: note,
  createdAt: at ?? DateTime(2026, 12, 5, 20, 30),
  orderId: orderId,
  orderEndedAt: endedAt,
  collectedPiasters: collected,
  earnedPiasters: earned,
  netPiasters: net,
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
