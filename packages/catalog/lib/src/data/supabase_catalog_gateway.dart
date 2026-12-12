import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/catalog_gateway.dart';

/// The only catalog code that talks to Supabase. Every read runs on the
/// signed-in session, so row level security decides what a customer sees
/// (active vendors, live items). No secret key is used here.
class SupabaseCatalogGateway implements CatalogGateway {
  const SupabaseCatalogGateway(this._client);

  /// The gateway on the app's initialised Supabase client (the auth
  /// module initialises it once at startup).
  SupabaseCatalogGateway.initialized() : _client = Supabase.instance.client;

  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> vendorCards({String? vendorId}) async {
    final rows = await _client.rpc(
      'catalog_vendor_cards',
      params: {'p_vendor_id': vendorId},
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
        .select(
          'id, category_id, name, description, is_available, sold_by_weight, '
          'sort_order, item_variants(id, label, price, is_available, '
          'sort_order)',
        )
        .eq('vendor_id', vendorId)
        .order('sort_order');
    // oldest branch first, the order place_order picks a pickup branch in
    // (0046), so the page and the order cannot name different branches
    final branches = await _client
        .from('vendor_branches')
        .select('address, address_i18n, phones')
        .eq('vendor_id', vendorId)
        .eq('is_active', true)
        .order('created_at')
        .order('id');
    return VendorMenuRows(
      categories: categories,
      items: items,
      branches: branches,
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
