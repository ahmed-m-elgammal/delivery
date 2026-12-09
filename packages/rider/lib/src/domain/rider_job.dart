import 'rider_order.dart';

/// What a job's money figure is, decided once so the label cannot drift from
/// the number under it.
enum RiderJobCash {
  /// The lead bag's own `cash_to_collect_piasters`: what the next door pays,
  /// with the order's fee inside it when that delivery is the one that writes
  /// the fee.
  door,

  /// The lead bag's own food cash (`cash_piasters`): its items minus discounts,
  /// exact, with the fee still to come. The server sends no door figure for it
  /// (0157 nulls that field while another bag of the order is open), and this
  /// card will not put an order aggregate in its place.
  food,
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

  /// The pickup the card leads with: the least advanced open bag, which is the
  /// next door he has to move. [statusCode] is the order's least advanced step
  /// as the server worked it out (0161), so the bag carrying it is the one to
  /// act on. A server older than 0161 sends no order step, and then the first
  /// bag is the job.
  RiderOrder get lead {
    final code = statusCode;
    for (final part in parts) {
      if (part.status == code) return part;
    }
    return parts.first;
  }

  /// The lead bag's own door figure, when the server sent one.
  int? get _doorCash => lead.cashToCollectPiasters;

  /// What the rider collects at the next door, from the server.
  ///
  /// Never the order's `order_cash_piasters`: that figure covers bags still
  /// with another shop, so it is not money he can take at a door and there is
  /// nowhere honest to put it on this card. A rider who read it beside a
  /// single pickup would collect 41.25 at a door that pays 50.
  int get cashPiasters => _doorCash ?? lead.cashPiasters;

  /// What [cashPiasters] is, so the card can label it for what it is.
  ///
  /// The ledger pays the rider a bag's items minus discounts at that door and
  /// puts the order's one fee on the first bag delivered (0028:213-224). So a
  /// door figure is what the next door pays and may be called "You collect";
  /// food alone, with the fee still to come, may not. Both getters read the
  /// same field, so the label cannot drift from the number under it.
  RiderJobCash get cashSource =>
      _doorCash != null ? RiderJobCash.door : RiderJobCash.food;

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
