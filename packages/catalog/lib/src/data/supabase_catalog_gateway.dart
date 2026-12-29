import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/catalog_gateway.dart';

/// The only catalog code that talks to Supabase. Every read runs on the
/// signed-in session, so row level security decides what a customer sees
/// (active vendors, live items). No secret key is used here.
/// The item columns the customer app needs, with the choices attached: an
/// item's groups, each group's options, and each option's price for a variant
/// where the vendor set one (option_variant_prices, 0004). Read through row
/// level security, which already limits options to a live vendor's items
/// (0022).
///
/// A weighed item's kilo price and the amounts the shop sells (0004:24-25,
/// 0004:51-59) ride on the item, so one read serves both kinds of row.
///
/// Every column named here has to exist in the table it is embedded under, or
/// PostgREST refuses the whole read ("column ... does not exist") and the menu
/// page has no items at all. An item's group order lives on the link row,
/// item_option_groups.sort_order (0004:75-80); option_groups itself has no
/// sort_order (0004:62-71), so the group embed never names one.
/// packages/catalog/test/item_columns_test.dart pins both halves of that.
const itemColumns =
    'id, category_id, name, description, is_available, sold_by_weight, '
    'price_per_kg, image_key, sort_order, '
    'weight_options(id, grams, sort_order), '
    'item_variants(id, label, price, is_available, sort_order), '
    'item_option_groups(sort_order, option_groups(id, name, kind, min_select, '
    'max_select, options(id, name, price, is_available, sort_order, '
    'option_variant_prices(variant_id, price))))';

class SupabaseCatalogGateway implements CatalogGateway {
  const SupabaseCatalogGateway(this._client);

  /// The gateway on the app's initialised Supabase client (the auth
  /// module initialises it once at startup).
  SupabaseCatalogGateway.initialized() : _client = Supabase.instance.client;

  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> vendorCards({
    String? vendorId,
    double? nearLat,
    double? nearLon,
  }) async {
    final rows = await _client.rpc(
      'catalog_vendor_cards',
      params: {
        'p_vendor_id': vendorId,
        // both or neither: half a point is not a point, and the function
        // returns a null distance rather than guessing
        'p_near_lat': nearLat,
        'p_near_lon': nearLon,
      },
    );
    return (rows as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<List<Map<String, dynamic>>> vendorTypes() async {
    final rows = await _client
        .from('vendor_types')
        .select('code, name')
        .eq('is_active', true)
        .order('sort_order');
    return rows;
  }

  @override
  Future<VendorMenuRows> vendorMenu(String vendorId) async {
    final categories = await _client
        .from('categories')
        .select('id, name, sort_order')
        .eq('vendor_id', vendorId)
        .eq('is_active', true)
        .order('sort_order');
    final items = await _client
        .from('items')
        .select(itemColumns)
        .eq('vendor_id', vendorId)
        .order('sort_order');
    // oldest branch first, the order place_order picks a pickup branch in
    // (0046), so the page and the order cannot name different branches. The
    // read is the function, not the table (0343): it answers a home kitchen's
    // name and prep time and null for her address and phones, so the page
    // cannot print her place even by accident.
    // the branch line is an extra, not the menu: a shop whose branch read
    // failed still lists its items, so it answers no branch rather than
    // failing the page (27 Dec: every shop died on one failed read)
    List<Map<String, dynamic>> branches;
    Object? branchError;
    try {
      branches = await _client.rpc(
        'vendor_public_branch',
        params: {'p_vendor_id': vendorId},
      );
    } catch (error) {
      // kept, not swallowed: the page shows this branch's address, so a failed
      // read has to reach the screen as a failed read rather than as a vendor
      // with no address
      branches = const [];
      branchError = error;
    }
    return VendorMenuRows(
      categories: categories,
      items: items,
      branches: branches,
      branchError: branchError,
    );
  }

  @override
  Future<List<Map<String, dynamic>>> vendorHours(String vendorId) async {
    final rows = await _client.rpc(
      'vendor_page_hours',
      params: {'p_vendor_id': vendorId},
    );
    return (rows as List).cast<Map<String, dynamic>>();
  }
}
