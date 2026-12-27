import 'package:core/core.dart';

import '../domain/catalog_gateway.dart';
import '../domain/catalog_repository.dart';
import '../domain/home_data.dart';
import '../domain/product.dart';
import '../domain/vendor.dart';
import '../domain/vendor_page_read_failure.dart';
import '../domain/vendor_page_data.dart';
import 'catalog_mapper.dart';

/// The live catalog: vendors, categories and menus from Supabase.
///
/// Not read here yet, by design: promos, the customer's address, the cart
/// badge count and the active and last order. Each arrives with its own
/// backend piece (promo and orders slices); until then the home shows no
/// promos and no order cards, and says nothing it cannot back.
class SupabaseCatalogRepository extends CatalogRepository {
  const SupabaseCatalogRepository(this._gateway);

  final CatalogGateway _gateway;

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) async {
    final types = await _gateway.vendorTypes();
    final cards = await _gateway.vendorCards(
      nearLat: nearLat,
      nearLon: nearLon,
    );
    final vendors = _vendors(cards, types);
    return HomeData(
      addressEn: '',
      addressAr: '',
      cartItemCount: 0,
      activeOrder: null,
      lastOrder: null,
      promos: const [],
      vendors: vendors,
      // the browse row is the same read's answer: which kinds have a shop
      // open right now, in the backend's own order
      vendorKinds: CatalogMapper.vendorKinds(types, vendors),
    );
  }

  @override
  Future<List<Vendor>> fetchVendorsForMap({
    double? nearLat,
    double? nearLon,
  }) async {
    final types = await _gateway.vendorTypes();
    final cards = await _gateway.vendorCards(
      nearLat: nearLat,
      nearLon: nearLon,
    );
    return _vendors(cards, types);
  }

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    // only this vendor's card, category names, branch and items are read. The
    // card comes first because an unlisted vendor fails here; the other three
    // reads then go out together, so a cold open pays for the slowest of them
    // rather than for their sum (the hours read was a fourth serial trip)
    final List<Map<String, dynamic>> cards;
    try {
      cards = await _gateway.vendorCards(vendorId: vendorId);
    } catch (error) {
      // the card is the page: no card, no name, no fee, nothing to draw
      throw VendorPageReadFailure('card', error);
    }
    if (cards.isEmpty) throw StateError('vendor $vendorId is not listed');
    // the extras answer [] rather than failing the page: a shop whose type
    // list, branch or hours read failed still has a menu to order from
    final typesFuture = _gateway
        .vendorTypes()
        .timeout(AppDuration.pageExtrasRead)
        .catchError((Object _) => <Map<String, dynamic>>[]);
    final menuFuture = _gateway.vendorMenu(vendorId);
    final hoursFuture = _gateway
        .vendorHours(vendorId)
        .timeout(AppDuration.pageExtrasRead)
        .catchError((Object _) => <Map<String, dynamic>>[]);
    final types = await typesFuture;
    final VendorMenuRows rows;
    try {
      rows = await menuFuture;
    } catch (error) {
      // the menu is the page too: categories and items are what a customer
      // came for
      throw VendorPageReadFailure('menu', error);
    }
    // the same branch whose address the page shows; every read orders
    // by creation then id, the rule place_order picks a pickup branch by (0035)
    final hoursRows = await hoursFuture;
    final hoursRow = hoursRows.isEmpty ? null : hoursRows.first;
    final branch = rows.branches.isEmpty ? null : rows.branches.first;
    // address_i18n holds the vendor's own Arabic and English lines (0051); the
    // single `address` column is the fallback for a branch written before it
    final plainAddress = (branch?['address'] as String?)?.trim() ?? '';
    final addressEn = CatalogMapper.text(branch?['address_i18n'], 'en');
    final addressAr = CatalogMapper.text(branch?['address_i18n'], 'ar');
    return VendorPageData(
      vendor: _vendors(cards, types).first,
      addressEn: addressEn.isEmpty ? plainAddress : addressEn,
      addressAr: addressAr.isEmpty ? plainAddress : addressAr,
      // the branch read is optional but not invisible: when it failed the page
      // says the address could not be loaded, not that the vendor has none
      branchUnavailable: rows.branchError != null,
      branchError: rows.branchError,
      sections: [
        for (final c in rows.categories)
          MenuSection(
            id: c['id'] as String,
            nameEn: CatalogMapper.text(c['name'], 'en'),
            nameAr: CatalogMapper.text(c['name'], 'ar'),
          ),
      ],
      products: CatalogMapper.products(rows.items),
      hours: CatalogMapper.hours(hoursRow?['hours']),
      closure: CatalogMapper.closure(hoursRow?['closure']),
      // a vendor with more than one branch shows which branch these hours and
      // this number belong to
      showBranchName: hoursRows.length > 1,
      branchNameEn: CatalogMapper.text(hoursRow?['branch_name'], 'en'),
      branchNameAr: CatalogMapper.text(hoursRow?['branch_name'], 'ar'),
      // the other branches, so the heading can tell whether this one's name
      // separates it from them or only repeats the vendor
      otherBranchNamesEn: [
        for (final row in hoursRows.skip(1))
          CatalogMapper.text(row['branch_name'], 'en'),
      ],
      otherBranchNamesAr: [
        for (final row in hoursRows.skip(1))
          CatalogMapper.text(row['branch_name'], 'ar'),
      ],
    );
  }

  List<Vendor> _vendors(
    List<Map<String, dynamic>> cards,
    List<Map<String, dynamic>> types,
  ) {
    final names = {for (final t in types) t['code']: t['name']};
    return [
      for (final card in cards)
        CatalogMapper.vendor(card, typeName: names[card['type_code']]),
    ];
  }
}
