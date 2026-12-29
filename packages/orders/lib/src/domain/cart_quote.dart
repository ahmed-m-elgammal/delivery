import 'order_placement.dart';

/// The delivery fee the server will charge, before the order exists (0079).
///
/// The cart cannot work the fee out itself: the card shows `from_fee`, which is
/// `base_delivery_fee`, and that is only the whole fee in flat mode. So the cart
/// asks the backend and shows its number, the same one `place_order` charges.
class CartQuote {
  const CartQuote({
    required this.itemsTotalPiasters,
    required this.deliveryFeePiasters,
    required this.totalPiasters,
    required this.mode,
    this.outOfRange = false,
    this.lines = const [],
  });

  final int itemsTotalPiasters;
  final int deliveryFeePiasters;
  final int totalPiasters;

  /// Which fee mode the server priced: `flat` or `per_distance`.
  final String mode;

  /// True when the address is outside the delivery range.
  final bool outOfRange;

  /// What the server charged for each line (0167). Empty on a quote that
  /// carries no lines, which is the shape a cart that does not read them gets.
  final List<CartQuoteLine> lines;

  factory CartQuote.fromJson(Map<String, dynamic> json) => CartQuote(
    itemsTotalPiasters: (json['items_total'] as num?)?.toInt() ?? 0,
    deliveryFeePiasters: (json['delivery_fee'] as num?)?.toInt() ?? 0,
    totalPiasters: (json['total'] as num?)?.toInt() ?? 0,
    mode: (json['mode'] as String?) ?? 'flat',
    outOfRange: (json['out_of_range'] as bool?) ?? false,
    lines: [
      for (final line in (json['lines'] as List?) ?? const [])
        if (line is Map<String, dynamic>) CartQuoteLine.fromJson(line),
    ],
  );
}

/// One line's price as the server charged it: the unit price for that exact
/// configuration, what the whole line came to, the item's name in both
/// languages and the choices it was priced with. The app shows these and never
/// adds anything to them (0167).
class CartQuoteLine {
  const CartQuoteLine({
    required this.variantId,
    required this.unitPricePiasters,
    required this.lineTotalPiasters,
    this.quantity = 1,
    this.optionIds = const [],
    this.weightOptionId,
    this.grams,
    this.nameEn,
    this.nameAr,
    this.variantLabelEn,
    this.variantLabelAr,
  });

  final String variantId;
  final List<String> optionIds;

  /// The amount the quote priced, for a weighed line (0369); null on a plain
  /// one. It is part of the line's identity in the cart, so the price lands on
  /// the 500 g line and not on the kilo one.
  final String? weightOptionId;

  /// What that line weighs, as the server counted it: the amount times the
  /// quantity. Null on a plain line.
  final int? grams;

  final int quantity;
  final int unitPricePiasters;

  /// What the server charged for the line: unit price times quantity, as the
  /// quote built it. Never recomputed in the app.
  final int lineTotalPiasters;

  /// The item's own name as the menu holds it, in each language. Either side
  /// can be missing, which is why the screen falls back to the other one.
  final String? nameEn;
  final String? nameAr;

  /// The size or variant the customer picked ("Large"), in each language.
  final String? variantLabelEn;
  final String? variantLabelAr;

  /// The name to draw for [lang], falling back to the other language and then
  /// to an empty string rather than a made-up word.
  String nameFor(String lang) =>
      lang == 'ar' ? (nameAr ?? nameEn ?? '') : (nameEn ?? nameAr ?? '');

  /// The variant label for [lang], or null when the item has none.
  String? variantLabelFor(String lang) => lang == 'ar'
      ? (variantLabelAr ?? variantLabelEn)
      : (variantLabelEn ?? variantLabelAr);

  factory CartQuoteLine.fromJson(Map<String, dynamic> json) {
    final quantity = (json['quantity'] as num?)?.toInt() ?? 1;
    final unit = (json['unit_price'] as num?)?.toInt() ?? 0;
    return CartQuoteLine(
      variantId: (json['variant_id'] as String?) ?? '',
      unitPricePiasters: unit,
      // a quote that predates 0167 carries no line_total; the unit price times
      // the quantity the server sent is then the same number it would have
      lineTotalPiasters:
          (json['line_total'] as num?)?.toInt() ?? unit * quantity,
      quantity: quantity,
      weightOptionId: json['weight_option_id'] as String?,
      grams: (json['grams'] as num?)?.toInt(),
      nameEn: _localized(json['name'], 'en'),
      nameAr: _localized(json['name'], 'ar'),
      variantLabelEn: _localized(json['variant_label'], 'en'),
      variantLabelAr: _localized(json['variant_label'], 'ar'),
      optionIds: [
        for (final option in (json['options'] as List?) ?? const [])
          if (option is Map && option['id'] is String) option['id'] as String,
      ],
    );
  }
}

/// One side of a localized jsonb value (`{"en": "...", "ar": "..."}`), or null
/// when that side is absent.
String? _localized(Object? value, String lang) {
  if (value is Map && value[lang] is String) return value[lang] as String;
  return null;
}

/// Who the cart asks for a quote. Kept apart from OrderPlacement so a build or a
/// test can have one without the other.
abstract interface class CartQuoteSource {
  /// Prices the cart's fee for the address the order will go to and the
  /// fulfilment the customer picked. A null [addressId] prices the customer's
  /// default address, which is what a build with no picker sends.
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  });
}
