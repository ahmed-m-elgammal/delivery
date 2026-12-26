import '../domain/home_data.dart';
import '../domain/vendor.dart';
import '../domain/vendor_kind.dart';

/// The home read as plain JSON, so the phone can keep it between launches
/// (idea 11). Only what the offline home draws is written: the address line,
/// cart badge, browse row and shops. Promos and the order cards are not kept.
abstract final class HomeCacheJson {
  /// The stored form of one home read.
  static Map<String, dynamic> encode(
    HomeData data,
    DateTime at, {
    String? addressLine,
  }) => {
    'at': at.toIso8601String(),
    'addressLine': addressLine,
    'addressEn': data.addressEn,
    'addressAr': data.addressAr,
    'cartItemCount': data.cartItemCount,
    'vendorKinds': [
      for (final kind in data.vendorKinds) vendorKindToJson(kind),
    ],
    'vendors': [for (final vendor in data.vendors) vendorToJson(vendor)],
  };

  /// The home read back, or null when the stored form is not one this build
  /// understands. A cache that cannot be read is not an error: the customer
  /// simply gets the offline screen without shops.
  static (HomeData, DateTime, String?)? decode(Object? stored) {
    if (stored is! Map) return null;
    final at = DateTime.tryParse('${stored['at'] ?? ''}');
    if (at == null) return null;
    final rows = stored['vendors'];
    if (rows is! List) return null;
    final kindRows = stored['vendorKinds'];
    return (
      HomeData(
        addressEn: '${stored['addressEn'] ?? ''}',
        addressAr: '${stored['addressAr'] ?? ''}',
        cartItemCount: (stored['cartItemCount'] as num?)?.toInt() ?? 0,
        activeOrder: null,
        lastOrder: null,
        promos: const [],
        vendorKinds: _vendorKindsFromJson(kindRows),
        vendors: [
          for (final row in rows)
            if (row is Map) vendorFromJson(row),
        ],
      ),
      at,
      stored['addressLine'] is String ? stored['addressLine'] as String : null,
    );
  }

  /// One browse card as JSON.
  static Map<String, dynamic> vendorKindToJson(VendorKind kind) => {
    'code': kind.code,
    'codes': kind.codes,
    'nameEn': kind.nameEn,
    'nameAr': kind.nameAr,
  };

  /// Browse cards back from their last home read. Ignore malformed or older
  /// rows rather than turning an unreadable cache into an offline failure.
  static List<VendorKind> _vendorKindsFromJson(Object? value) {
    if (value is! List) return const [];
    final kinds = <VendorKind>[];
    for (final row in value) {
      if (row is! Map) continue;
      final kind = vendorKindFromJson(row);
      if (kind != null) kinds.add(kind);
    }
    return kinds;
  }

  /// One browse card back from its last home read.
  static VendorKind? vendorKindFromJson(Map<dynamic, dynamic> row) {
    final code = row['code'];
    final codes = row['codes'];
    final nameEn = row['nameEn'];
    final nameAr = row['nameAr'];
    if (code is! String ||
        code.isEmpty ||
        codes is! List ||
        codes.any((value) => value is! String) ||
        nameEn is! String ||
        nameAr is! String) {
      return null;
    }
    return VendorKind(
      code: code,
      codes: [for (final value in codes) value as String],
      nameEn: nameEn,
      nameAr: nameAr,
    );
  }

  /// One shop as JSON. Every field the card draws is here; nothing the card
  /// does not draw is.
  static Map<String, dynamic> vendorToJson(Vendor vendor) => {
    'id': vendor.id,
    'nameEn': vendor.nameEn,
    'nameAr': vendor.nameAr,
    'typeEn': vendor.typeEn,
    'typeAr': vendor.typeAr,
    'typeCode': vendor.typeCode,
    'etaMin': vendor.etaMinMinutes,
    'etaMax': vendor.etaMaxMinutes,
    'fee': vendor.deliveryFeePiasters,
    'status': vendor.status.name,
    'hoursEn': vendor.hoursLineEn,
    'hoursAr': vendor.hoursLineAr,
    'catsEn': vendor.categoriesEn,
    'catsAr': vendor.categoriesAr,
    'fleet': vendor.fleet.name,
    'recentOrders': vendor.recentOrders,
    'isNew': vendor.isNew,
    'promoEn': vendor.promoEn,
    'promoAr': vendor.promoAr,
    'branchName': vendor.branchName,
    'branchAddress': vendor.branchAddress,
    'branchPhones': vendor.branchPhones,
    'lat': vendor.latitude,
    'lon': vendor.longitude,
    'distance': vendor.distanceMeters,
    'logoKey': vendor.logoKey,
    'coverKey': vendor.coverKey,
    'opensAt': vendor.opensAt?.toIso8601String(),
  };

  /// One shop back. A stored status or fleet this build does not know falls back
  /// to the closed and platform cases, which are the ones a card draws safely.
  static Vendor vendorFromJson(Map<dynamic, dynamic> row) => Vendor(
    id: '${row['id'] ?? ''}',
    nameEn: '${row['nameEn'] ?? ''}',
    nameAr: '${row['nameAr'] ?? ''}',
    typeEn: '${row['typeEn'] ?? ''}',
    typeAr: '${row['typeAr'] ?? ''}',
    typeCode: row['typeCode'] as String?,
    etaMinMinutes: (row['etaMin'] as num?)?.toInt() ?? 0,
    etaMaxMinutes: (row['etaMax'] as num?)?.toInt() ?? 0,
    deliveryFeePiasters: (row['fee'] as num?)?.toInt() ?? 0,
    status: VendorStatus.values.firstWhere(
      (value) => value.name == row['status'],
      orElse: () => VendorStatus.closed,
    ),
    hoursLineEn: '${row['hoursEn'] ?? ''}',
    hoursLineAr: '${row['hoursAr'] ?? ''}',
    categoriesEn: [
      for (final name in (row['catsEn'] as List?) ?? const []) '$name',
    ],
    categoriesAr: [
      for (final name in (row['catsAr'] as List?) ?? const []) '$name',
    ],
    fleet: DeliveryFleet.values.firstWhere(
      (value) => value.name == row['fleet'],
      orElse: () => DeliveryFleet.marketak,
    ),
    recentOrders: (row['recentOrders'] as num?)?.toInt() ?? 0,
    isNew: row['isNew'] == true,
    promoEn: row['promoEn'] as String?,
    promoAr: row['promoAr'] as String?,
    branchName: row['branchName'] as String?,
    branchAddress: row['branchAddress'] as String?,
    branchPhones: [
      for (final phone in (row['branchPhones'] as List?) ?? const []) '$phone',
    ],
    latitude: (row['lat'] as num?)?.toDouble(),
    longitude: (row['lon'] as num?)?.toDouble(),
    distanceMeters: (row['distance'] as num?)?.toDouble(),
    logoKey: row['logoKey'] as String?,
    coverKey: row['coverKey'] as String?,
    opensAt: DateTime.tryParse('${row['opensAt'] ?? ''}'),
  );
}
