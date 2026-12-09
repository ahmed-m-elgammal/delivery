import 'rider_order.dart';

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
  int? get cashPiasters {
    final first = parts.first;
    final order = first.orderCashPiasters;
    if (order != null) return order;
    if (parts.length > 1) return null;
    return first.cashToCollectPiasters ?? first.cashPiasters;
  }

  /// The earliest ready time among the bags still open, so the job sorts where
  /// its oldest bag would have.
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
  // The server's own order is ready_at nulls last, then created_at: a job
  // takes the place of its oldest bag.
  jobs.sort((a, b) {
    final left = a.readyAt;
    final right = b.readyAt;
    if (left == null && right == null) return 0;
    if (left == null) return 1;
    if (right == null) return -1;
    return left.compareTo(right);
  });
  return jobs;
}
