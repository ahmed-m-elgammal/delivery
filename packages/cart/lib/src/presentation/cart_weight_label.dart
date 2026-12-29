import 'package:catalog/catalog.dart';
import 'package:core/core.dart';

import '../../l10n/cart_localizations.dart';

/// The amount a cart line is for, written the way both languages read it: whole
/// kilos as kilos ("1 kg"), everything else in grams ("500 g"). The digits stay
/// Western in both languages (Ali's rule).
///
/// The same rule as the item page's (catalog's weightAmountFor); the words come
/// from this module's own ARB, because a module never borrows another module's
/// screen text.
String cartWeightLabel(CartLocalizations l10n, int grams) {
  final wholeKilos = grams >= 1000 && grams % 1000 == 0;
  final value = AppNumberFormat.integer(wholeKilos ? grams ~/ 1000 : grams, 'en');
  return wholeKilos
      ? l10n.cartLineWeightKilograms(value)
      : l10n.cartLineWeightGrams(value);
}

/// The sentence a weighed line earns when the amount it was bought at is gone:
/// the shop stopped selling it while the cart was saved, so the line is kept
/// with no amount rather than deleted under the customer. Null when there is
/// nothing to say.
String? weightAmountGoneText(CartLocalizations l10n, CartLine line) =>
    line.product.soldByWeight && line.weightOption == null
    ? l10n.cartWeightAmountGone
    : null;
