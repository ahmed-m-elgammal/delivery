import 'promo_code.dart';

/// Promo validation seam: the cart validates codes through this
/// interface so the composition root owns the instance and the real
/// backend can replace the fixture later.
abstract interface class PromoRepository {
  /// Returns the code when valid, null when it is not.
  Future<PromoCode?> validate(String code);
}
