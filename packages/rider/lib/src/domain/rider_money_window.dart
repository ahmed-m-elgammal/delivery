import 'rider_statement.dart';

/// Midnight on the phone's own calendar, the day boundary the Done tab uses
/// for "today".
DateTime startOfRiderDay(DateTime at) => DateTime(at.year, at.month, at.day);

/// The two money figures the Done tab prints, read off the entries on screen:
/// what the orders dated today earned, and what every loaded entry earned.
///
/// The boundary of "today" is midnight on the phone's own calendar, the same
/// boundary the day headers under this figure use: the app carries no time
/// zone database, so the OS gives a rider in Egypt the Cairo day and the
/// server's `ended_at` arrives on the device clock (AppInstant.parse). A
/// server-side Cairo wall clock is the fix if this screen ever needs the day
/// to be the company's rather than the phone's.
///
/// Each entry is one order and carries its order's own `earned`, summed in
/// SQL over the whole ledger (0147), so this adds one order once. A row that
/// belongs to no order - a hand-in, a credit, a payout - carries no earning
/// and adds nothing. Nothing here touches the ledger: it is a read of what the
/// server already said.
class RiderMoneyWindow {
  const RiderMoneyWindow({
    required this.today,
    required this.period,
    required this.start,
    required this.todayComplete,
  });

  /// Reads the figures off [entries], with [from] as the first instant of
  /// today and [hasMore] saying whether the ledger holds entries older than
  /// the ones loaded.
  factory RiderMoneyWindow.of(
    Iterable<RiderLedgerRow> entries, {
    required DateTime from,
    required bool hasMore,
  }) {
    var today = 0;
    var period = 0;
    DateTime? oldest;
    for (final entry in entries) {
      final at = entry.displayAt;
      final earned = entry.earnedPiasters ?? 0;
      if (at == null) continue;
      period += earned;
      if (oldest == null || at.isBefore(oldest)) oldest = at;
      if (!at.isBefore(from)) today += earned;
    }
    return RiderMoneyWindow(
      today: today,
      period: period,
      start: oldest,
      todayComplete: !hasMore || (oldest != null && oldest.isBefore(from)),
    );
  }

  /// What the orders dated today earned, in piasters.
  final int today;

  /// What every loaded entry earned, in piasters.
  final int period;

  /// The first day [period] covers: the oldest entry loaded, or null when
  /// nothing is loaded.
  final DateTime? start;

  /// False when the entries loaded do not reach back past midnight, so [today]
  /// is a floor rather than the whole day.
  final bool todayComplete;
}
