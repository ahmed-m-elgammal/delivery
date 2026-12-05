import 'package:flutter/foundation.dart';

/// A code picked on a home promo (tasks 5.3), held until the cart opens
/// and applies it. One instance, like the other startup seams (B12 rule).
final pendingPromoCode = ValueNotifier<String?>(null);

/// The held promo code, handed to the cart once.
String? takePendingPromoCode() {
  final code = pendingPromoCode.value;
  pendingPromoCode.value = null;
  return code;
}
