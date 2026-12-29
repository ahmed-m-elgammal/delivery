import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/dish_hit.dart';
import '../domain/dish_search_repository.dart';

/// Calls the search_dishes RPC (0078) on the signed-in session. Matching,
/// ranking and open now all happen in the database.
class SupabaseDishSearchRepository implements DishSearchRepository {
  const SupabaseDishSearchRepository(this._client);

  SupabaseDishSearchRepository.initialized()
    : _client = Supabase.instance.client;

  final SupabaseClient _client;

  @override
  Future<List<DishHit>> search(String query, {bool openOnly = false}) async {
    final rows = await _client.rpc(
      'search_dishes',
      params: {'p_query': query, 'p_open_only': openOnly},
    );
    return [
      for (final row in (rows as List).cast<Map<String, dynamic>>())
        DishHit(
          itemId: row['item_id'] as String,
          variantId: row['variant_id'] as String,
          vendorId: row['vendor_id'] as String,
          nameEn: _name(row['item_name'], 'en'),
          nameAr: _name(row['item_name'], 'ar'),
          vendorNameEn: _name(row['vendor_name'], 'en'),
          vendorNameAr: _name(row['vendor_name'], 'ar'),
          pricePiasters: (row['price'] as num).toInt(),
          soldByWeight: row['sold_by_weight'] == true,
          isOpen: row['is_open'] as bool? ?? false,
          // 0078 does not carry the photo yet; the column is read here so the
          // card's slot fills the day the function returns it, with no layout
          // change on the screen
          imageKey: row['image_key'] as String?,
        ),
    ];
  }

  /// Backend names arrive as {en, ar}; a missing language falls back to
  /// the other one, like the rest of the catalog.
  static String _name(Object? json, String language) {
    if (json is! Map) return '';
    final other = language == 'en' ? 'ar' : 'en';
    return (json[language] as String?) ?? (json[other] as String?) ?? '';
  }
}
