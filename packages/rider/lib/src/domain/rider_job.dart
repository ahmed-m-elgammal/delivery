import 'rider_order.dart';

/// What a job's money figure is, decided once so the label cannot drift from
/// the number under it.
enum RiderJobCash {
  /// A bag's own `cash_to_collect_piasters`: what the next door pays.
  door,

  /// The order's cash (`order_cash_piasters`): every open bag's items and, while
  /// the fee is uncollected, the order's one fee. Not a single door's figure.
  order,

  /// One bag on a server that sent no door figure and no order figure: its
  /// items alone, with the fee still to come.
  food,

  /// More than one bag and no order figure: nothing honest to print.
  none,
}

/// One order on the rider home: every open bag of it, on one card.
///
/// One order goes to one rider and a second bag joins the rider already
/// carrying the first (0132, 0133), but `rider_orders()` answers one entry per
/// open bag. The home used to draw one card per entry, so a two-bag order read
/// as two separate jobs. A job groups the bags by the order id the card now
/// carries (0161).
///
/// The money and the headline step are the server's, never a sum made here:
/// [cashPiasters] is `order_cash_piasters` and [statusCode] is `order_status`.
/// A server older than 0161 sends neither, and then a job is a single bag: the
/// grouping is only as good as the order id it was given.
class RiderJob {
  const RiderJob({required this.orderId, required this.parts});

  /// The order these bags belong to, or null when the server did not say.
  final String? orderId;

  /// The order's open bags, oldest ready first, exactly as the server ordered
  /// them.
  final List<RiderOrder> parts;

  /// How many pickups are left on this order: one per open bag.
  int get pickupCount => parts.length;

  /// The step the card leads with: the order's least advanced open bag as the
  /// server worked it out. Falls back to the first bag's own step when the
  /// server did not send an order-level one.
  String get statusCode => parts.first.orderStatus ?? parts.first.status;

  /// What the rider collects at the door for the whole order, from the server.
  ///
  /// With one bag and an older server that sent no order figure, the bag's own
  /// door figure (`cash_to_collect_piasters`) is the order's, so it is used and
  /// nothing is added up. With more than one bag and no order figure there is
  /// no honest number to print - a sum made here could disagree with the
  /// ledger - so none is shown.
  int? get cashPiasters => switch (cashSource) {
    RiderJobCash.door => parts.first.cashToCollectPiasters,
    RiderJobCash.order => parts.first.orderCashPiasters,
    RiderJobCash.food => parts.first.cashPiasters,
    RiderJobCash.none => null,
  };

  /// What [cashPiasters] is, so the card can label it for what it is.
  ///
  /// The ledger pays the rider a bag's items minus discounts at that door, and
  /// puts the order's one delivery fee on the first bag delivered (0028). So
  /// only a bag's own `cash_to_collect_piasters` is what the next door pays;
  /// the order figure covers every open bag and, while the fee is uncollected,
  /// the fee too, which no single door pays. It must never be called "You
  /// collect".
  RiderJobCash get cashSource {
    final first = parts.first;
    // One open bag left: the server's figure for it is the next door's.
    if (parts.length == 1 && first.cashToCollectPiasters != null) {
      return RiderJobCash.door;
    }
    if (first.orderCashPiasters != null) return RiderJobCash.order;
    if (parts.length > 1) return RiderJobCash.none;
    return first.cashToCollectPiasters != null
        ? RiderJobCash.door
        : RiderJobCash.food;
  }

  /// Whether the order's delivery fee is still to be collected. While it is,
  /// the card says where it goes, so the rider is never left guessing.
  bool get feeToCollect => !parts.first.deliveryFeeCollected;

  /// The earliest ready time among the bags still open, for the line the card
  /// prints under the pickups. The list order is the server's, not this.
  DateTime? get readyAt {
    DateTime? earliest;
    for (final part in parts) {
      final ready = part.readyAt;
      if (ready == null) continue;
      if (earliest == null || ready.isBefore(earliest)) earliest = ready;
    }
    return earliest;
  }
}

/// Groups a flat list of open bags into one job per order, keeping the
/// server's order. A bag whose card carries no order id keeps its own job:
/// there is nothing to prove it belongs with another.
///
/// This runs on every poll (30 s), so it must survive a second bag arriving
/// (0133) and a bag finishing: both only change the list the next read
/// returns, and the grouping is rebuilt from it each time.
List<RiderJob> groupIntoJobs(List<RiderOrder> orders) {
  final byOrder = <String, List<RiderOrder>>{};
  final jobs = <RiderJob>[];
  for (final order in orders) {
    final orderId = order.orderId;
    if (orderId == null) {
      jobs.add(RiderJob(orderId: null, parts: [order]));
      continue;
    }
    byOrder.putIfAbsent(orderId, () => []).add(order);
  }
  for (final entry in byOrder.entries) {
    jobs.add(RiderJob(orderId: entry.key, parts: entry.value));
  }
  // The order is the server's, kept as it arrived: `rider_orders()` sorts by
  // ready_at nulls last, then created_at, then id (0111:48), and two bags of
  // one order share a ready time often enough that re-sorting by readyAt alone
  // would let rows swap places between polls. A job takes the place of its
  // first bag in that list, which is the place of its oldest one.
  return jobs;
}
