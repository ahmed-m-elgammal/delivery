import 'package:core/core.dart';

/// One shift, as `rider_shift_summary` returns it (0188): the period the rider
/// worked, the orders it finished, and the money the ledger wrote inside it.
///
/// Every figure is the server's, summed from the same ledger rows the money tab
/// reads (0187), so the shift and the statement cannot disagree about the same
/// entry. The only arithmetic here is the duration, and it is two times the
/// server sent.
///
/// The payload is never absent: a rider who has never had a shift gets one with
/// no [shiftId] and zeroes, because "not on shift yet" is an answer the presence
/// control has to draw, not a failed read.
class RiderShift {
  const RiderShift({
    required this.isOpen,
    required this.isOnline,
    required this.hasRiderRow,
    required this.orders,
    required this.collectedPiasters,
    required this.earnedPiasters,
    required this.netPiasters,
    required this.balancePiasters,
    this.shiftId,
    this.startedAt,
    this.endedAt,
    this.settlementId,
    this.settledAt,
    this.settledPiasters,
  });

  /// Throws when the payload carries no `balance`: a shift that did not arrive
  /// is a failed read, and the screen's error state says so. The other figures
  /// default to zero, which is what a shift with no work in it holds.
  factory RiderShift.fromJson(Map<String, dynamic> json) => RiderShift(
    shiftId: _text(json['shift_id']),
    startedAt: AppInstant.parse(json['started_at']),
    endedAt: AppInstant.parse(json['ended_at']),
    isOpen: json['is_open'] == true,
    isOnline: json['is_online'] == true,
    hasRiderRow: json['has_rider_row'] == true,
    orders: _int(json['orders']),
    collectedPiasters: _int(json['collected']),
    earnedPiasters: _int(json['earned']),
    netPiasters: _int(json['net']),
    balancePiasters: _required(json['balance']),
    settlementId: _text(json['settlement_id']),
    settledAt: AppInstant.parse(json['settled_at']),
    settledPiasters: json['settled_amount'] == null ? null : _int(json['settled_amount']),
  );

  /// The shift's id, or null when the rider has never had one.
  final String? shiftId;

  /// When the period started, as the server's clock had it.
  final DateTime? startedAt;

  /// When it ended; null while it is running.
  final DateTime? endedAt;

  /// True while the period is still running.
  final bool isOpen;

  /// `riders.is_online`: whether he is taking work right now. Only meaningful
  /// while [isOpen], because the server writes the flag and the shift together
  /// (0188) and cannot be online without one.
  final bool isOnline;

  /// False for an approved rider whose riders row is missing: the presence bar
  /// says so rather than offering a start that cannot work.
  final bool hasRiderRow;

  /// Deliveries finished inside the period, one per order: a two-vendor order
  /// the rider carried both bags of is one delivery here, as it is on the
  /// history tab and on the money tab's line.
  final int orders;

  /// The customers' cash he took inside the period.
  final int collectedPiasters;

  /// His cut of the delivery fees inside the period.
  final int earnedPiasters;

  /// The period's own effect on the balance: [collectedPiasters] less
  /// [earnedPiasters], plus any adjustment the ledger wrote on one of its
  /// orders (0147's `net`).
  final int netPiasters;

  /// The whole account, every shift: what a settlement walks back to zero.
  final int balancePiasters;

  /// The settlement that closed this shift (0237), or null while it is still
  /// open, or closed and not yet settled at the counter. One shift takes one
  /// settlement, so this is that settlement or nothing.
  final String? settlementId;

  /// When the counter settled it.
  final DateTime? settledAt;

  /// What that settlement recorded: positive is cash he handed in, negative is
  /// money paid out to him. The server's sign, not a direction worked out here.
  final int? settledPiasters;

  bool get hasShift => shiftId != null;

  /// True once the shift has been settled at the counter.
  bool get isSettled => settlementId != null;

  /// True when the settlement paid him instead of taking cash: his cut came out
  /// higher than the cash he collected.
  bool get settledAsPayout => (settledPiasters ?? 0) < 0;

  /// How long he has been (or was) on shift as of [now]. Null with no shift.
  Duration? durationAsOf(DateTime now) {
    final from = startedAt;
    if (from == null) return null;
    final to = endedAt ?? now;
    final d = to.difference(from);
    return d.isNegative ? Duration.zero : d;
  }
}

/// Reads the rider's shift, starts one and ends one. All three are the server's
/// (0188) and scope themselves to the caller, so there is no account to pass.
abstract interface class RiderShiftRepository {
  /// The open shift, or the last one that closed; a payload with no shift when
  /// he has never had one.
  Future<RiderShift> load();

  /// Opens a shift and puts him online with it. Throws [RiderRefusal] when the
  /// server refuses (one is already running, or there is no riders row).
  Future<RiderShift> start();

  /// Closes the open shift and takes him offline. Throws [RiderRefusal] when
  /// the server refuses (a delivery is unfinished, or nothing is running).
  Future<RiderShift> end();
}

int _int(Object? value) => (value as num?)?.toInt() ?? 0;

int _required(Object? value) {
  if (value is! num) throw const FormatException('rider_shift: no balance');
  return value.toInt();
}

String? _text(Object? value) {
  final text = value is String ? value.trim() : null;
  return text == null || text.isEmpty ? null : text;
}
