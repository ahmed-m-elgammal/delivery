import 'package:flutter/foundation.dart';

import 'package:promo/promo.dart';

/// The promo code applied to the cart, and what the backend says it is worth.
///
/// The backend is the only place a discount is computed (0029), so this asks it
/// and keeps the answer; nothing here works a discount out. A newer apply, a
/// removal or a newer re-price wins, so a slow answer for an older cart never
/// lands on a newer one.
///
/// Kept out of the view model so the view model stays about the order, the same
/// shape [CartQuoteReader] and [CartRefresher] already use.
class CartPromo {
  CartPromo({required this.repository, required this.onChanged});

  /// Who prices a code; the cart never prices one itself.
  final PromoRepository repository;

  /// Told when the state moved, so the screen redraws.
  final VoidCallback onChanged;

  PromoPrice? _applied;
  int _token = 0;
  bool _applying = false;
  bool _invalid = false;
  String? _refusal;

  /// The applied promo and what it is worth, or null when none applies.
  PromoPrice? get applied => _applied;

  /// True while a code is being validated; the view shows Apply loading.
  bool get applying => _applying;

  /// True after the last entered code failed validation; the view shows the
  /// field error until the text changes or a code applies.
  bool get invalid => _invalid;

  /// Why the last code was refused, in the backend's own word (`not_found`,
  /// `already_used`, ...), or null when the refusal named none. The field turns
  /// it into the sentence the customer reads.
  String? get refusal => _refusal;

  Future<PromoAnswer> _price(
    String code,
    List<PromoLine> lines,
    int deliveryFeePiasters,
  ) => repository.price(
    code: code,
    lines: lines,
    deliveryFeePiasters: deliveryFeePiasters,
  );

  /// Apply button callback. Empty input is ignored; a new code replaces the
  /// applied one.
  Future<void> apply(
    String code, {
    required List<PromoLine> lines,
    required int deliveryFeePiasters,
  }) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty || _applying) return;
    _applying = true;
    _invalid = false;
    _refusal = null;
    onChanged();
    final token = ++_token;
    final PromoAnswer answer;
    try {
      answer = await _price(trimmed, lines, deliveryFeePiasters);
    } on Object {
      // offline, or the backend never answered. The button must stop loading
      // and the field must say the check did not happen: a spinner that never
      // ends is the one state the customer cannot act on.
      if (token != _token) return;
      _applying = false;
      _invalid = true;
      _refusal = 'failed';
      onChanged();
      return;
    }
    if (token != _token) return;
    _applying = false;
    final promo = answer.price;
    if (promo == null) {
      _invalid = true;
      // the backend said why: six reasons used to reach the field as one
      _refusal = answer.refusal;
    } else {
      _applied = promo;
      _invalid = false;
      _refusal = null;
    }
    onChanged();
  }

  /// Re-prices the applied code after the cart, the delivery fee or the address
  /// moved. A code the cart moved out of reach is dropped and shown as
  /// rejected, instead of keeping a discount the backend will refuse at place
  /// time.
  Future<void> reprice({
    required List<PromoLine> lines,
    required int deliveryFeePiasters,
  }) async {
    final applied = _applied;
    if (applied == null) return;
    final token = ++_token;
    final PromoAnswer answer;
    try {
      answer = await _price(applied.code, lines, deliveryFeePiasters);
    } on Object {
      // a re-price that could not reach the server says nothing about the code,
      // so the applied discount stands and nothing is claimed
      return;
    }
    if (token != _token) return;
    final price = answer.price;
    if (price == null) {
      _applied = null;
      _invalid = true;
      _refusal = answer.refusal;
    } else {
      _applied = price;
      _refusal = null;
    }
    onChanged();
  }

  /// Typing after an invalid attempt clears the error.
  void textChanged() {
    if (!_invalid) return;
    _invalid = false;
    _refusal = null;
    onChanged();
  }

  /// Remove button on the applied promo row.
  void remove() {
    if (_applied == null) return;
    _token++;
    // an apply still in flight is now an answer for a code this cart no longer
    // has: it returns on the token and never reaches the line below, so the
    // flag is cleared here or the Apply button stays loading for the session
    _applying = false;
    _applied = null;
    _invalid = false;
    _refusal = null;
    onChanged();
  }

  /// The order went through, so the code is spent. A re-price still in flight
  /// must not resurrect it.
  void clear() {
    _token++;
    // same as remove(): a token mismatch returns before the flag is lowered
    _applying = false;
    _applied = null;
    _invalid = false;
    _refusal = null;
  }

  /// place_order rolled the whole order back (0045), so the discount the cart
  /// still shows is not real: drop it and show the code as rejected.
  void reject() {
    _token++;
    _applying = false;
    _applied = null;
    _invalid = true;
    // the reason is already on the checkout line, which names it
    _refusal = null;
  }
}
