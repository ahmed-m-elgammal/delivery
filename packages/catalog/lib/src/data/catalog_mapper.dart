import '../domain/branch_hours.dart';
import '../domain/item_options.dart';
import '../domain/product.dart';
import '../domain/weight_option.dart';
import '../domain/vendor.dart';
import '../domain/vendor_kind.dart';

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
    // when an open shop shuts, in the same Cairo wall-clock shape as nextOpen
    final closes = DateTime.tryParse('${row['closes_local'] ?? ''}');
    return Vendor(
      id: row['vendor_id'] as String,
      nameEn: text(row['name'], 'en'),
      nameAr: text(row['name'], 'ar'),
      typeEn: text(typeName, 'en'),
      typeAr: text(typeName, 'ar'),
      typeCode: row['type_code'] as String?,
      logoKey: row['logo_key'] as String?,
      coverKey: row['cover_key'] as String?,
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
      closesAt: isOpen ? closes : null,
      closesSoon: isOpen && (row['closing_soon'] as bool? ?? false),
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
      // 0228: the branch's point and, when the caller passed one, the distance
      // from the customer's. Absent on an older function, so both stay null
      // rather than defaulting to zero - zero is a real coordinate.
      latitude: (row['lat'] as num?)?.toDouble(),
      longitude: (row['lon'] as num?)?.toDouble(),
      distanceMeters: (row['distance_m'] as num?)?.toDouble(),
    );
  }

  /// Home's browse row, built from the two reads the home already makes: the
  /// active `vendor_types` rows in the table's sort order, and the vendors.
  /// A kind appears only while one of its vendors is open, so the row never
  /// offers a card with nothing behind it.
  ///
  /// The market codes share one card ([_kindGroups]); every other code is its
  /// own. A group keeps the place of the first of its codes in the table's
  /// order, and that row's name.
  static List<VendorKind> vendorKinds(
    List<Map<String, dynamic>> types,
    List<Vendor> vendors,
  ) {
    final open = [
      for (final vendor in vendors)
        if (!vendor.isClosed) vendor,
    ];
    final cards = <String, VendorKind>{};
    for (final type in types) {
      final code = type['code'] as String?;
      if (code == null || code.isEmpty) continue;
      final display = _kindGroups[code] ?? code;
      final existing = cards[display];
      cards[display] = VendorKind(
        code: display,
        codes: [...?existing?.codes, code],
        nameEn: existing?.nameEn ?? text(type['name'], 'en'),
        nameAr: existing?.nameAr ?? text(type['name'], 'ar'),
      );
    }
    return [
      for (final card in cards.values)
        if (open.any(card.covers)) card,
    ];
  }

  /// Codes that are one card on home: a customer looking for groceries does
  /// not care which of the three a shop was filed under.
  static const Map<String, String> _kindGroups = {
    'supermarket': 'market',
    'store': 'market',
    // docs/plan-mart-and-home-kitchen-v1.md names the home-kitchen kind
    // home_kitchen; the app ships home_food_made, and its label and badge are
    // keyed on that code. Mapping here means the kind is born with one code,
    // so the view never has to translate a name it was handed.
    'home_kitchen': 'home_food_made',
  };

  static List<String> _names(List json, String languageCode) => [
    for (final n in json)
      if (text(n, languageCode).isNotEmpty) text(n, languageCode),
  ];

  /// One product per variant: the product id is the variant id, because
  /// that is what an order line points at (schema-v1 item_variants). A
  /// labelled variant reads "Item - label".
  ///
  /// A weighed item is one product, not one per variant: the customer buys an
  /// amount, not a size (rules-v1 section 10). Its id is the item's first
  /// variant, which is the row a line points at, and its price is the kilo
  /// price the shop set. This used to skip every sold-by-weight item, so a
  /// supermarket's rice was not on its own page and nothing said why.
  ///
  /// Each variant carries the item's choices with the add-on resolved for
  /// that variant: the vendor's override where there is one
  /// (option_variant_prices), the option's own price otherwise. That is a
  /// lookup, not arithmetic: both figures are the server's rows.
  static List<Product> products(List<Map<String, dynamic>> items) {
    final out = <Product>[];
    for (final item in items) {
      final itemAvailable = item['is_available'] as bool? ?? true;
      if (item['sold_by_weight'] == true) {
        final weighed = _weighedProduct(item, itemAvailable);
        if (weighed != null) out.add(weighed);
        continue;
      }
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
            optionGroups: optionGroups(item['item_option_groups'], v['id']),
            imageKey: item['image_key'] as String?,
          ),
        );
      }
    }
    return out;
  }

  /// A weighed item as one product: the first variant is the row a line points
  /// at, the kilo price is the figure the row prints, and the amounts are the
  /// shop's own rows. Null when the item has no variant at all: a line cannot
  /// name one, so the item cannot be sold, and inventing a variant here would
  /// hide that from everyone (see 0369's note on the same limit).
  static Product? _weighedProduct(Map item, bool itemAvailable) {
    final variants = [
      ...((item['item_variants'] as List?) ?? const []).cast<Map>(),
    ]..sort((a, b) => _order(a).compareTo(_order(b)));
    if (variants.isEmpty) return null;
    final anchor = variants.first;
    final amounts = [
      ...((item['weight_options'] as List?) ?? const []).cast<Map>(),
    ]..sort((a, b) => _order(a).compareTo(_order(b)));
    return Product(
      id: anchor['id'] as String,
      nameEn: text(item['name'], 'en'),
      nameAr: text(item['name'], 'ar'),
      sectionId: (item['category_id'] as String?) ?? '',
      // the kilo price, which is what a weighed row prints beside its unit
      pricePiasters: (item['price_per_kg'] as num?)?.toInt() ?? 0,
      descriptionEn: text(item['description'], 'en'),
      descriptionAr: text(item['description'], 'ar'),
      // the variant is the row a line points at, so an item whose variant is
      // switched off cannot be sold either: the plain path below reads the same
      // two flags, and a row that ignored this one offered a dish the quote
      // then refused (reviewer fault A4)
      soldOut: !itemAvailable || anchor['is_available'] == false,
      optionGroups: optionGroups(item['item_option_groups'], anchor['id']),
      imageKey: item['image_key'] as String?,
      soldByWeight: true,
      pricePerKgPiasters: (item['price_per_kg'] as num?)?.toInt(),
      weightOptions: [
        for (final row in amounts)
          if (row['id'] is String && (row['grams'] as num?) != null)
            WeightOption(
              id: row['id'] as String,
              grams: (row['grams'] as num).toInt(),
            ),
      ],
    );
  }

  /// The choices an item offers, with [variantId]'s price for each one. A group
  /// with no readable options drops out: it would render as a heading with
  /// nothing under it.
  static List<ItemOptionGroup> optionGroups(Object? itemGroups, Object? variantId) {
    final links = [...((itemGroups as List?) ?? const []).cast<Map>()]
      ..sort((a, b) => _order(a).compareTo(_order(b)));
    final out = <ItemOptionGroup>[];
    for (final link in links) {
      final group = link['option_groups'];
      if (group is! Map) continue;
      final rows = [...((group['options'] as List?) ?? const []).cast<Map>()]
        ..sort((a, b) => _order(a).compareTo(_order(b)));
      final options = <ItemOption>[];
      for (final row in rows) {
        options.add(
          ItemOption(
            id: row['id'] as String,
            nameEn: text(row['name'], 'en'),
            nameAr: text(row['name'], 'ar'),
            pricePiasters: _optionPrice(row, variantId),
            isAvailable: row['is_available'] as bool? ?? true,
          ),
        );
      }
      if (options.isEmpty) continue;
      out.add(
        ItemOptionGroup(
          id: group['id'] as String,
          nameEn: text(group['name'], 'en'),
          nameAr: text(group['name'], 'ar'),
          kind: ItemOptionKind.fromWire(group['kind'] as String?),
          options: options,
          minSelect: (group['min_select'] as num?)?.toInt() ?? 0,
          maxSelect: (group['max_select'] as num?)?.toInt(),
        ),
      );
    }
    return out;
  }

  /// One option's add-on for [variantId]: the vendor's per-variant price where
  /// it exists, else the option's own (0004 option_variant_prices).
  static int _optionPrice(Map option, Object? variantId) {
    final base = (option['price'] as num?)?.toInt() ?? 0;
    for (final override in (option['option_variant_prices'] as List?) ?? const []) {
      if (override is! Map || override['variant_id'] != variantId) continue;
      return (override['price'] as num?)?.toInt() ?? base;
    }
    return base;
  }

  static int _order(Map m) => (m['sort_order'] as num?)?.toInt() ?? 0;

  /// The week from a `vendor_page_hours` row: weekday plus 'HH:MM' strings, as
  /// the server sent them. A row missing a field is skipped rather than
  /// crashing the page.
  static List<OpeningWindow> hours(Object? json) {
    final out = <OpeningWindow>[];
    for (final row in (json as List?) ?? const []) {
      if (row is! Map) continue;
      final weekday = (row['weekday'] as num?)?.toInt();
      final opens = row['opens'] as String?;
      final closes = row['closes'] as String?;
      if (weekday == null || opens == null || closes == null) continue;
      out.add(OpeningWindow(weekday: weekday, opens: opens, closes: closes));
    }
    return out;
  }

  /// The closure covering now, when the server sent one. Its ending time is
  /// Cairo wall clock, parsed as is, the way `next_open_local` is.
  static BranchClosure? closure(Object? json) {
    if (json is! Map) return null;
    final ends = DateTime.tryParse('${json['ends_local'] ?? ''}');
    if (ends == null) return null;
    final reason = json['reason'];
    // a closure written before 0042 kept its reason as a JSON string rather
    // than a bilingual object; it still reads, in both languages
    final plain = reason is String ? reason.trim() : '';
    return BranchClosure(
      endsLocal: ends,
      dayOffset: (json['ends_day_offset'] as num?)?.toInt() ?? 0,
      reasonEn: plain.isNotEmpty ? plain : text(reason, 'en'),
      reasonAr: plain.isNotEmpty ? plain : text(reason, 'ar'),
    );
  }

  static String _variantName(Object? name, Object? label, String lang) {
    final base = text(name, lang);
    final suffix = text(label, lang);
    return suffix.isEmpty ? base : '$base$variantSeparator$suffix';
  }
}
