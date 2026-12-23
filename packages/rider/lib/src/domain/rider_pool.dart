import 'package:core/core.dart';

import 'rider_order.dart';

/// One vendor's bag inside a pool order: the vendor, its branch and how far
/// the branch is from the rider.
class RiderPoolVendor {
  const RiderPoolVendor({
    required this.nameAr,
    required this.nameEn,
    this.branchName,
    this.branchAddress,
    this.distanceM,
  });

  factory RiderPoolVendor.fromJson(Map<String, dynamic> json) =>
      RiderPoolVendor(
        nameAr: (json['vendor_name_ar'] ?? '') as String,
        nameEn: (json['vendor_name_en'] ?? json['vendor_name_ar'] ?? '')
            as String,
        branchName: json['branch_name'] as String?,
        branchAddress: json['branch_address'] as String?,
        distanceM: (json['distance_m'] as num?)?.round(),
      );

  final String nameAr;
  final String nameEn;
  final String? branchName;
  final String? branchAddress;

  /// Metres from the rider's last known point; null when either point is
  /// missing. Never guessed.
  final int? distanceM;

  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;
}

/// One order waiting for a rider, as `rider_pool()` lists it. A cart with two
/// vendors is one order with two [vendors]; whoever takes it takes both bags
/// and the one delivery fee.
///
/// There is no customer field on purpose: until a rider takes the order they
/// have no reason to know who lives at the door (0084: only `rider_card_json`
/// carries that, for a part already theirs).
class RiderPoolOrder {
  const RiderPoolOrder({
    required this.orderId,
    required this.number,
    required this.vendors,
    required this.itemCount,
    required this.cashPiasters,
    required this.deliveryFeePiasters,
    required this.deliveryFeeCollected,
    this.collectsAtDoor = true,
    this.readyAt,
    this.distanceM,
    this.needsPreparation = true,
  });

  factory RiderPoolOrder.fromJson(Map<String, dynamic> json) => RiderPoolOrder(
    orderId: json['order_id'] as String,
    number: (json['number'] ?? '') as String,
    readyAt: AppInstant.parse(json['ready_at']),
    // absent from an older server, and then the card keeps its old wording
    needsPreparation: json['needs_preparation'] != false,
    distanceM: (json['distance_m'] as num?)?.round(),
    itemCount: (json['item_count'] as num?)?.toInt() ?? 0,
    cashPiasters: (json['cash_piasters'] as num?)?.toInt() ?? 0,
    deliveryFeePiasters: (json['delivery_fee_piasters'] as num?)?.toInt() ?? 0,
    deliveryFeeCollected: json['delivery_fee_collected'] == true,
    // Whether the rider takes money at the door for this order, the same flag
    // the card he already owns carries (0248's collects_at_door, on
    // rider_pool_json). Anything but an explicit false is cash: an older
    // server, or a payload with the field null, must never make a cash order
    // look paid before a rider has even taken it.
    collectsAtDoor: json['collects_at_door'] != false,
    vendors: [
      for (final v in (json['vendors'] as List? ?? const []))
        RiderPoolVendor.fromJson(v as Map<String, dynamic>),
    ],
  );

  final String orderId;
  final String number;
  final DateTime? readyAt;
  final List<RiderPoolVendor> vendors;

  /// Nearest branch of the order, or null when no distance is known.
  final int? distanceM;

  /// Whether any bag still waiting in this order has to be cooked. False means
  /// every waiting bag can be collected now, so there is no ready time to show
  /// and nothing to wait for (0131). A bag with nothing to prepare is in the
  /// pool from placement, where `readyAt` is null by design.
  final bool needsPreparation;

  final int itemCount;

  /// Food cash for every waiting bag, no delivery fee.
  final int cashPiasters;

  /// The order's one delivery fee, after discounts.
  final int deliveryFeePiasters;
  final bool deliveryFeeCollected;

  /// Whether the rider takes money at the door for this order. False when the
  /// customer already paid, and then the card shows no figure at all: the
  /// server sends `cash_piasters` as 0 for those, and a zero is still an amount
  /// on a card whose whole purpose is to tell a rider what he earns.
  final bool collectsAtDoor;
}

/// The pool as the server answered it, with the rider's own cap so the screen
/// can say "finish your current delivery first" before a tap.
class RiderPoolSnapshot {
  const RiderPoolSnapshot({
    required this.orders,
    required this.online,
    required this.activeClaims,
    required this.maxActiveClaims,
    required this.serverTime,
  });

  factory RiderPoolSnapshot.fromJson(Map<String, dynamic> json) =>
      RiderPoolSnapshot(
        orders: [
          for (final o in (json['orders'] as List? ?? const []))
            RiderPoolOrder.fromJson(o as Map<String, dynamic>),
        ],
        online: json['online'] == true,
        activeClaims: (json['active_claims'] as num?)?.toInt() ?? 0,
        maxActiveClaims: (json['max_active_claims'] as num?)?.toInt() ?? 1,
        serverTime:
            AppInstant.parse(json['server_time']) ??
            (throw const FormatException('rider_pool sent no server_time')),
      );

  final List<RiderPoolOrder> orders;
  final bool online;

  /// Open orders the rider holds (orders, not bags).
  final int activeClaims;
  final int maxActiveClaims;
  final DateTime serverTime;

  /// Only lets the screen say why before the tap; the server refuses anyway.
  bool get atCap => activeClaims >= maxActiveClaims;
}

/// Another rider took the order, or a bag of it, first.
class PoolTakenException implements Exception {
  const PoolTakenException();
}

/// The rider is at the cap the server enforces (`rider_max_active_claims`).
class PoolCapException implements Exception {
  const PoolCapException();
}

/// The rider is offline, so the pool is closed to them.
class PoolOfflineException implements Exception {
  const PoolOfflineException();
}

/// A vendor's own rider: online, but their orders come through the vendor.
class PoolVendorRiderException implements Exception {
  const PoolVendorRiderException();
}

/// Where the pool and the claim come from.
abstract interface class RiderPoolRepository {
  Future<RiderPoolSnapshot> load();

  /// Takes the whole order. Answers one assigned card per bag
  /// (`rider_card_json`), which is where the customer details first appear.
  /// Throws [PoolTakenException], [PoolCapException], [PoolOfflineException],
  /// [PoolVendorRiderException], [NotARiderException] or
  /// [NotSignedInException].
  Future<List<RiderOrder>> claim(String orderId);
}
