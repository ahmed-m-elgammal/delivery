import '../../l10n/catalog_localizations.dart';

/// The sentence a weighed line's refusal earns, or null when the refusal is
/// not about weight.
///
/// 0370 refuses a weighed line three ways: no amount chosen, an amount the
/// shop does not sell, and an item with no kilo price. Each has an answer the
/// customer can act on, so each gets its own sentence; anything else (an
/// option sold out mid-tap, a dropped connection) keeps the generic one.
/// The code arrives as the server sends it: 0372 raises
/// `message = 'price_item_line:' || v_line.weight_error`, and the page holds
/// that whole string. The bare code is accepted too, because a local refusal
/// has no prefix to carry.
String? weightRefusalText(CatalogLocalizations l10n, String? code) {
  final bare = code == null
      ? null
      : (code.contains(':') ? code.split(':').last : code);
  return switch (bare) {
    'weight_amount_required' => l10n.itemWeightAmountRequired,
    'weight_amount_invalid' => l10n.itemWeightAmountInvalid,
    'weight_price_missing' => l10n.itemWeightPriceMissing,
    _ => null,
  };
}
