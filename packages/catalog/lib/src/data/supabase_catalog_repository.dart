import '../domain/catalog_gateway.dart';
import '../domain/catalog_repository.dart';
import '../domain/home_data.dart';
import '../domain/product.dart';
import '../domain/vendor.dart';
import '../domain/vendor_page_data.dart';
import 'catalog_mapper.dart';

/// The live catalog: vendors, categories and menus from Supabase.
///
/// Not read here yet, by design: promos, the customer's address, the cart
/// badge count and the active and last order. Each arrives with its own
/// backend piece (promo and orders slices); until then the home shows no
/// promos and no order cards, and says nothing it cannot back.
class SupabaseCatalogRepository implements CatalogRepository {
  const SupabaseCatalogRepository(this._gateway);

  final CatalogGateway _gateway;

  @override
  Future<HomeData> fetchHome() async {
    final types = await _gateway.vendorTypes();
    final cards = await _gateway.vendorCards();
    return HomeData(
      addressEn: '',
      addressAr: '',
      cartItemCount: 0,
      activeOrder: null,
      lastOrder: null,
      promos: const [],
      categories: types.map(CatalogMapper.category).toList(),
      vendors: _vendors(cards, types),
    );
  }

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    // only this vendor's card, category names, branch and items are read
    final cards = await _gateway.vendorCards(vendorId: vendorId);
    if (cards.isEmpty) throw StateError('vendor $vendorId is not listed');
    final types = await _gateway.vendorTypes();
    final rows = await _gateway.vendorMenu(vendorId);
    final branch = rows.branches.isEmpty ? null : rows.branches.first;
    final address = (branch?['address'] as String?) ?? '';
    final phones = (branch?['phones'] as List?)?.cast<String>() ?? const [];
    return VendorPageData(
      vendor: _vendors(cards, types).first,
      addressEn: address,
      addressAr: address,
      phone: phones.isEmpty ? '' : phones.first,
      sections: [
        for (final c in rows.categories)
          MenuSection(
            id: c['id'] as String,
            nameEn: CatalogMapper.text(c['name'], 'en'),
            nameAr: CatalogMapper.text(c['name'], 'ar'),
          ),
      ],
      products: CatalogMapper.products(rows.items),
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
