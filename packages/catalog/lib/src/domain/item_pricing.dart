import 'package:flutter/foundation.dart';

import 'cart_repository.dart';

/// What the server says one configured line costs right now: the variant's
/// price, what the choices add, and the choices themselves as the server priced
/// them (flow 1.4).
///
/// The item page renders these numbers. It never adds an option to a price
/// itself, so the figure the customer reads before adding is the figure the
/// cart and the order will be charged.
@immutable
class ItemLinePrice {
  const ItemLinePrice({
    required this.unitPricePiasters,
    required this.basePricePiasters,
    required this.optionsTotalPiasters,
    required this.options,
    this.available = true,
    required this.quantity,
    required this.lineTotalPiasters,
    this.orderedGrams,
  });

  /// `price_item_line` (0164). A missing `unit_price` throws instead of reading
  /// as zero: a price the server did not send is not a free item.
  factory ItemLinePrice.fromJson(Map<String, dynamic> json) {
    final unit = (json['unit_price'] as num?)?.toInt();
    if (unit == null) {
      throw const ItemPriceFailure('price_item_line:unreadable');
    }
    return ItemLinePrice(
      unitPricePiasters: unit,
      basePricePiasters: (json['base_price'] as num?)?.toInt() ?? unit,
      optionsTotalPiasters: (json['options_total'] as num?)?.toInt() ?? 0,
      available: json['available'] as bool? ?? true,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      lineTotalPiasters: (json['line_total'] as num?)?.toInt() ?? unit,
      orderedGrams: (json['ordered_grams'] as num?)?.toInt(),
      options: [
        for (final row in (json['options'] as List?) ?? const [])
          if (row is Map)
            ChosenOption(
              id: row['id'] as String,
              nameEn: _text(row['name'], 'en'),
              nameAr: _text(row['name'], 'ar'),
              pricePiasters: (row['price'] as num?)?.toInt() ?? 0,
            ),
      ],
    );
  }

  /// The server's price for one unit of this configuration.
  final int unitPricePiasters;

  /// The variant's own price, without the choices.
  final int basePricePiasters;

  /// What the choices add, as the server added them.
  final int optionsTotalPiasters;

  /// The choices, in the order the server lists them, with their add-ons.
  final List<ChosenOption> options;

  /// False when the item or one of its choices went off sale while the customer
  /// was choosing.
  final bool available;

  /// How many the price was asked for.
  final int quantity;

  /// The grams this line weighs, for a weighed item: the amount times the
  /// quantity, as the server counted it (0369). Null on a plain line.
  final int? orderedGrams;

  /// What the line costs at [quantity], multiplied by the server, so the figure
  /// on the add button is never the app's arithmetic.
  final int lineTotalPiasters;

  static String _text(Object? json, String languageCode) {
    if (json is! Map) return '';
    final wanted = json[languageCode];
    final other = json[languageCode == 'ar' ? 'en' : 'ar'];
    for (final value in [wanted, other]) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return '';
  }
}

/// Where the item page asks what a selection costs. A build with no backend
/// (the demo and the previews) leaves it null and the page shows the menu's own
/// price without a server figure.
abstract interface class ItemPricing {
  /// Prices one configured line. Throws [ItemPriceFailure] with the server's
  /// code when the selection is not one the item sells.
  Future<ItemLinePrice> priceLine({
    required String variantId,
    List<String> optionIds = const [],
    int quantity = 1,
    String? weightOptionId,
  });
}

/// A refusal from the pricing call, carrying the backend's own code
/// (`price_item_line:group_min` and so on), never server prose.
class ItemPriceFailure implements Exception {
  const ItemPriceFailure(this.code);

  final String code;

  @override
  String toString() => 'ItemPriceFailure($code)';
}
