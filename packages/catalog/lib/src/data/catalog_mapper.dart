import '../domain/category.dart';
import '../domain/product.dart';
import '../domain/vendor.dart';

/// Between an item name and its size label, e.g. "Pizza - Large". Punctuation
/// only, kept in one named place; both languages read well with it.
const variantSeparator = ' - ';

/// Pure row-to-model mapping for the Supabase catalog (no network).
abstract final class CatalogMapper {
  /// The Arabic or English side of a `{ar, en}` jsonb name. A side the
  /// vendor never wrote falls back to the other one, never to empty.
  static String text(Object? json, String languageCode) {
    if (json is! Map) return '';
    final wanted = json[languageCode];
    final other = json[languageCode == 'ar' ? 'en' : 'ar'];
    for (final v in [wanted, other]) {
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return '';
  }

  static Category category(Map<String, dynamic> row) => Category(
    id: row['code'] as String,
    nameEn: text(row['name'], 'en'),
    nameAr: text(row['name'], 'ar'),
  );

  /// A card row from `catalog_vendor_cards()`; its `category_names` fill the
  /// category line.
  static Vendor vendor(Map<String, dynamic> row, {Object? typeName}) {
    final categoryNames = (row['category_names'] as List?) ?? const [];
    final isOpen = row['is_open'] as bool? ?? false;
    final isBusy = row['is_busy'] as bool? ?? false;
    final prep = (row['prep_time_min'] as num?)?.toInt() ?? 0;
    // Cairo wall-clock time from the backend, parsed as is: no time zone
    // conversion, so a phone in another zone shows the same opening time.
    final nextOpen = DateTime.tryParse('${row['next_open_local'] ?? ''}');
    return Vendor(
      id: row['vendor_id'] as String,
      nameEn: text(row['name'], 'en'),
      nameAr: text(row['name'], 'ar'),
      typeEn: text(typeName, 'en'),
      typeAr: text(typeName, 'ar'),
      typeCode: row['type_code'] as String?,
      // No address yet: prep time is both bounds (decided with main on
      // the 0034 PR; no travel allowance is invented).
      etaMinMinutes: prep,
      etaMaxMinutes: prep,
      deliveryFeePiasters: (row['from_fee'] as num?)?.toInt() ?? 0,
      status: !isOpen
          ? VendorStatus.closed
          : (isBusy ? VendorStatus.busy : VendorStatus.open),
      hoursLineEn: '',
      hoursLineAr: '',
      opensAt: isOpen ? null : nextOpen,
      categoriesEn: _names(categoryNames, 'en'),
      categoriesAr: _names(categoryNames, 'ar'),
      fleet: row['delivery_mode'] == 'own_riders'
          ? DeliveryFleet.vendor
          : DeliveryFleet.marketak,
      recentOrders: (row['recent_orders'] as num?)?.toInt() ?? 0,
      isNew: row['is_new'] as bool? ?? false,
      branchName: row['branch_name'] as String?,
      branchAddress: row['branch_address'] as String?,
      branchPhones: [
        for (final phone in (row['branch_phones'] as List?) ?? const [])
          if ((phone as String?)?.trim().isNotEmpty ?? false) phone as String,
      ],
    );
  }

  static List<String> _names(List json, String languageCode) => [
    for (final n in json)
      if (text(n, languageCode).isNotEmpty) text(n, languageCode),
  ];

  /// One product per variant: the product id is the variant id, because
  /// that is what an order line points at (schema-v1 item_variants). A
  /// labelled variant reads "Item - label". Items sold by weight are left
  /// out until weight ordering exists.
  static List<Product> products(List<Map<String, dynamic>> items) {
    final out = <Product>[];
    for (final item in items) {
      if (item['sold_by_weight'] == true) continue;
      final itemAvailable = item['is_available'] as bool? ?? true;
      final variants = [
        ...((item['item_variants'] as List?) ?? const []).cast<Map>(),
      ]..sort((a, b) => _order(a).compareTo(_order(b)));
      for (final v in variants) {
        out.add(
          Product(
            id: v['id'] as String,
            nameEn: _variantName(item['name'], v['label'], 'en'),
            nameAr: _variantName(item['name'], v['label'], 'ar'),
            sectionId: (item['category_id'] as String?) ?? '',
            pricePiasters: (v['price'] as num).toInt(),
            descriptionEn: text(item['description'], 'en'),
            descriptionAr: text(item['description'], 'ar'),
            soldOut: !itemAvailable || v['is_available'] == false,
          ),
        );
      }
    }
    return out;
  }

  static int _order(Map m) => (m['sort_order'] as num?)?.toInt() ?? 0;

  static String _variantName(Object? name, Object? label, String lang) {
    final base = text(name, lang);
    final suffix = text(label, lang);
    return suffix.isEmpty ? base : '$base$variantSeparator$suffix';
  }
}
