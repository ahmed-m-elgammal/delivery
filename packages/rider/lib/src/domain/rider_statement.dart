import 'package:core/core.dart';

/// The rider's own money, as `rider_statement` returns it (0090, redefined in
/// 0103). Every figure here is the server's. The screen prints these and never
/// derives one from another, and it never sums [rows] to make a sixth number: a
/// page of rows is not the complete set, and the ledger already answered.
///
/// The identity the server keeps, and the only one that holds:
///   balance = collected - earned - handed_in + paid_out
/// 0097 says only cash_collected, rider_earning and settlement ever land on a
/// rider account, so nothing is left over today. A screen that computed one of
/// these from the others would drift silently the day a fourth entry type gets
/// a writer, and it would be answering a question the ledger owns.
///
/// The order e2e (daef5055, leg G) is the test of that identity: a part driven
/// through delivery leaves collected = items - vendor_discount -
/// promo_discount + fee - delivery_discount and rider_earning =
/// -(fee - commission), and settling exactly the balance leaves zero.
class RiderStatement {
  const RiderStatement({
    required this.balancePiasters,
    required this.earnedPiasters,
    required this.collectedPiasters,
    required this.handedInPiasters,
    required this.paidOutPiasters,
    required this.rows,
  });

  /// Throws when the payload carries no `balance` or no `rows`: a statement
  /// that did not arrive is a failed read, and the screen's error state says so.
  /// Defaulting them to zero and to an empty list would print a settled account
  /// and "no entries yet" for money nobody read.
  factory RiderStatement.fromJson(Map<String, dynamic> json) => RiderStatement(
    balancePiasters: _required(json['balance'], 'balance'),
    earnedPiasters: _int(json['earned']),
    collectedPiasters: _int(json['collected']),
    handedInPiasters: _int(json['handed_in']),
    paidOutPiasters: _int(json['paid_out']),
    rows: [
      for (final row in _requiredRows(json['rows']))
        RiderLedgerRow.fromJson((row! as Map<Object?, Object?>).cast()),
    ],
  );

  /// What is between him and the market: positive he owes it, negative it owes
  /// him, zero they are square.
  final int balancePiasters;

  /// His cut of every delivery fee, all time, positive (the function negates
  /// the ledger's negative amount).
  final int earnedPiasters;

  /// The customers' cash he took at the door, all time.
  final int collectedPiasters;

  /// Money in: the cash he handed over. Positive, never a negative payout.
  final int handedInPiasters;

  /// Money out: what the company paid him. Positive, so a payout never reads
  /// as a negative hand-in. 0103 added it beside [handedInPiasters].
  final int paidOutPiasters;

  /// The newest entries first: at most one page of them.
  final List<RiderLedgerRow> rows;
}

/// One ledger entry on the rider's own account, as `rider_statement` sends it.
class RiderLedgerRow {
  const RiderLedgerRow({
    required this.id,
    required this.kind,
    required this.amountPiasters,
    this.note,
    this.createdAt,
    this.orderCode,
    this.collectedPiasters,
    this.earnedPiasters,
    this.netPiasters,
    this.orderId,
    this.orderEndedAt,
  });

  factory RiderLedgerRow.fromJson(Map<String, dynamic> json) {
    final amount = _int(json['amount']);
    return RiderLedgerRow(
      id: _int(json['id']),
      kind: _kind(json['entry_type'] as String?, amount),
      amountPiasters: amount,
      note: _text(json['note']),
      createdAt: AppInstant.parse(json['created_at']),
      orderCode: _text(json['order_code']),
      collectedPiasters: _intOrNull(json['collected']),
      earnedPiasters: _intOrNull(json['earned']),
      netPiasters: _intOrNull(json['net']),
      orderId: _text(json['order_id']),
      orderEndedAt: AppInstant.parse(json['ended_at']),
    );
  }

  /// The cursor for the next page: the statement pages by `p_before = id`.
  final int id;

  final RiderLedgerKind kind;

  /// Signed as the ledger holds it: a positive amount adds to what he owes, a
  /// negative one takes away from it.
  final int amountPiasters;

  final String? note;
  final DateTime? createdAt;

  /// The order this entry came from, when it came from one. Two cash rows can
  /// carry the same code while a single earning row covers the order: cash is
  /// written per part and the earning once, on the part delivered first, so the
  /// rider who delivers the second bag of a split order earns nothing for it.
  /// Rows carry no part_id, so the screen labels them and never adds them.
  final String? orderCode;

  /// What he collected on this row's order, every part of it, summed by the
  /// server over the whole order (0147). Null when the row belongs to no order,
  /// which is every hand-in, credit and payout.
  final int? collectedPiasters;

  /// What he earned on this row's order: the fee less the commission, positive,
  /// summed by the server the same way.
  final int? earnedPiasters;

  /// What this row's order leaves him owing the company: the order's collected
  /// less its earned, and it is the server's sum of every amount on the order
  /// that is not a settlement, so a correction on the order is inside it.
  /// Positive means he owes it. Null when the row belongs to no order.
  ///
  /// All three are the server's, never the screen's: [rows] is one page, a
  /// split order's cash is written per part while its earning is written once,
  /// and the figures have to agree with [RiderStatement.balancePiasters] above
  /// them, which sums the whole ledger.
  final int? netPiasters;

  /// The order this row came from, as the ledger holds it. The screen draws one
  /// line per order and keys that on this id, not on [orderCode]: the code is
  /// six characters a human reads, and two orders sharing one would collapse
  /// into a single line with one of them silently gone.
  ///
  /// It is the database's uuid, so it arrives as text and is kept as text. A
  /// cast to a number threw on every real payload - "type 'String' is not a
  /// subtype of type 'num?'" - and the money tab showed its error state on every
  /// device; no fixture caught it because every fixture predated the field.
  final String? orderId;

  /// When he finished this row's order: the last bag's delivery, as the server
  /// reads it (0147). Null when the row belongs to no order, and null while the
  /// order still has a bag with him.
  ///
  /// The money tab dates an order's line by this rather than by [createdAt],
  /// because the ledger writes the earning minutes after the delivery and the
  /// history tab dates the same order by the delivery (0148). One order, one
  /// time, on both tabs.
  final DateTime? orderEndedAt;

  /// What the screen keys a line on: the order's id when the server sent one
  /// (0147 does, on every row of an order), and the code otherwise, for a
  /// payload captured before the id was in it.
  Object? get orderKey => orderId ?? orderCode;

  /// The time this line is dated by: the order's own end when it has one, and
  /// the moment the row was written when it is not an order.
  DateTime? get displayAt => orderEndedAt ?? createdAt;
}

/// The entry types a rider account carries (0097), plus a neutral case for
/// anything else. A payout and a hand-in are both `settlement` and differ only
/// by sign: `rows` carries no settlement_id and no method, so the screen can
/// say which way the money went and never how.
enum RiderLedgerKind { cashCollected, earning, handedIn, paidOut, other }

RiderLedgerKind _kind(String? entryType, int amount) => switch (entryType) {
  'cash_collected' => RiderLedgerKind.cashCollected,
  'rider_earning' => RiderLedgerKind.earning,
  // -in, +out: the ledger's sign is the only thing that tells them apart
  'settlement' => amount < 0
      ? RiderLedgerKind.handedIn
      : RiderLedgerKind.paidOut,
  // Anything the ledger grows later: a neutral row, never one of the three
  // above. Showing an unknown entry as cash or earning would put a figure in
  // the wrong part of a rider's own money.
  _ => RiderLedgerKind.other,
};

/// Reads the rider's own statement, one page at a time. [before] is the id of
/// the last row already shown; the function scopes itself to the caller, so
/// there is no account to pass.
abstract interface class RiderStatementRepository {
  Future<RiderStatement> load({int limit = 20, int? before});
}

int _int(Object? value) => (value as num?)?.toInt() ?? 0;

/// A figure that is null when the payload has none: an order's totals are null
/// on a row that belongs to no order, which is not the same as zero.
int? _intOrNull(Object? value) => (value as num?)?.toInt();

/// A figure the screen prints. Missing is not zero.
int _required(Object? value, String key) {
  if (value is! num) throw FormatException('rider_statement: no $key');
  return value.toInt();
}

/// The page of rows. Missing is not an empty account.
List<Object?> _requiredRows(Object? value) {
  if (value is! List) throw const FormatException('rider_statement: no rows');
  return value.cast<Object?>();
}

String? _text(Object? value) {
  final text = value is String ? value.trim() : null;
  return text == null || text.isEmpty ? null : text;
}
