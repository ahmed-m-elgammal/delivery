import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/item_pricing.dart';

/// The item page's price, from the one resolver on the server (0164).
class SupabaseItemPricing implements ItemPricing {
  const SupabaseItemPricing(this._client);

  SupabaseItemPricing.initialized() : _client = Supabase.instance.client;

  final SupabaseClient _client;

  @override
  Future<ItemLinePrice> priceLine({
    required String variantId,
    List<String> optionIds = const [],
    int quantity = 1,
    String? weightOptionId,
  }) async {
    try {
      final answer = await _client.rpc(
        'price_item_line',
        params: {
          'p_variant_id': variantId,
          'p_option_ids': optionIds,
          'p_quantity': quantity,
          // 0372: the amount the customer picked, never a number of grams and
          // never a price - the server reads the shop's own row
          'p_weight_option_id': weightOptionId,
        },
      );
      return ItemLinePrice.fromJson((answer as Map).cast<String, dynamic>());
    } on PostgrestException catch (error) {
      // 'price_item_line:<code>' and nothing else; the screen maps the code
      throw ItemPriceFailure(error.message);
    }
  }
}
