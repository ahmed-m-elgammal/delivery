import 'package:catalog/catalog.dart';
import 'package:promo/promo.dart';

import 'cart_promo.dart';
import 'cart_promo_repricing.dart';

/// The code side of the checkout: what the backend priced, and the code that
/// arrived before the cart had a price to price it against.
///
/// Its own object because the view model is at the file-size cap, and because
/// the pending code has one rule worth keeping in one place: it is applied by
/// the first quote that lands, and it dies with the cart it arrived for.
class CartPromoFlow {
  CartPromoFlow({
    required this.promo,
    required this.parts,
    required this.deliveryFee,
  });

  final CartPromo promo;

  /// The cart as it stands, read when a code is priced.
  final List<CartVendorPart> Function() parts;

  /// The delivery fee the server last quoted, or null before a quote lands.
  final int? Function() deliveryFee;

  String? _pending;

  PromoPrice? get applied => promo.applied;
  bool get applying => promo.applying;
  bool get invalid => promo.invalid;
  String? get refusal => promo.refusal;

  void textChanged() => promo.textChanged();
  void remove() => promo.remove();

  /// Apply: empty input is ignored, a new code replaces the applied one, and a
  /// cart with no price yet keeps the code until the quote answers.
  Future<void> apply(String code) {
    final fee = deliveryFee();
    if (fee == null) {
      final trimmed = code.trim();
      _pending = trimmed.isEmpty ? null : trimmed;
      return Future<void>.value();
    }
    return promo.apply(code, lines: promoLinesFor(parts()), deliveryFeePiasters: fee);
  }

  /// The cart, the fee or the address moved: the applied code is priced again,
  /// so the discount the customer reads is the one place_order will charge.
  void reprice() {
    final fee = deliveryFee();
    if (fee == null) return;
    repriceAppliedPromo(promo, parts: parts(), deliveryFeePiasters: fee);
  }

  /// A quote landed: the code that was waiting for one is priced now.
  void onQuote() {
    final code = _pending;
    if (code == null || deliveryFee() == null) return;
    _pending = null;
    apply(code);
  }

  /// The cart is being emptied: a code waiting for a price must not outlive it.
  void dropPending() => _pending = null;
}
