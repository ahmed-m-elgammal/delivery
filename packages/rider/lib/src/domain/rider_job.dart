import 'rider_order.dart';

/// What a job's money figure is, decided once so the label cannot drift from
/// the number under it.
enum RiderJobCash {
  /// A bag's own `cash_to_collect_piasters`: what that delivery pays, with the
  /// order's fee inside it when that delivery is the one that writes the fee.
  door,

  /// A bag's own food cash (`cash_piasters`): its items minus discounts, exact,
  /// with no fee in it. The server sends no door figure for that bag (0157
  /// nulls the field while another bag of the order is open).
  food,

  /// Money that already arrived: the customer paid before the rider got
  /// there (0248's collects_at_door is false). There is no figure, because
  /// there is nothing to collect and a zero would read as an amount.
  prepaid,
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
/// each bag's own figure is [RiderPartCash.of] and [statusCode] is
/// `order_status`. A server older than 0161 sends no order step, and then a job
/// is a single bag: the grouping is only as good as the order id it was given.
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

  /// Whether the order's fee is already inside one of the rows' figures.
  ///
  /// A bag's `cash_to_collect_piasters` carries the order's one fee when that
  /// delivery is the one that writes it, so the card's fee line names the fee
  /// rather than promising it with a later delivery. With no door figure on any
  /// bag, no amount has the fee in it and the line has to say where it comes
  /// from.
  bool get feeInRow =>
      !prepaid && parts.any((part) => part.cashToCollectPiasters != null);

  /// Whether the order's delivery fee is still to be collected. While it is,
  /// the card says where it goes, so the rider is never left guessing.
  /// Never on a prepaid order: the rider takes nothing at that door, so a line
  /// about where the fee goes would describe money that never moves.
  bool get feeToCollect => !prepaid && !parts.first.deliveryFeeCollected;

  /// True when every open bag of the order is paid before the door. Then the
  /// card shows no figure and no fee note at all.
  bool get prepaid => parts.every((part) => !part.collectsAtDoor);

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

/// One bag's money, as that bag's own row on the job card shows it.
///
/// Every figure is the bag's own, so every figure is true on its own and
/// nothing is added up: with two bags the rider may be carrying both to one
/// door or one now and one later, and a single total would be wrong in one of
/// those. The order's `order_cash_piasters` is never used here, because it
/// covers bags still with another shop and no door pays it.
class RiderPartCash {
  const RiderPartCash._(this.source, this.piasters);

  /// What the figure is, so the row's label cannot drift from the number.
  final RiderJobCash source;

  /// The amount, from the server, in piasters. Null on a prepaid bag: there is
  /// no amount to show, and a zero would be a figure the rider could read as
  /// something to collect.
  final int? piasters;

  /// The bag's own door figure when the server sent one, else its food cash.
  factory RiderPartCash.of(RiderOrder part) {
    if (!part.collectsAtDoor) {
      return const RiderPartCash._(RiderJobCash.prepaid, null);
    }
    final door = part.cashToCollectPiasters;
    return door != null
        ? RiderPartCash._(RiderJobCash.door, door)
        : RiderPartCash._(RiderJobCash.food, part.cashPiasters);
  }
}
