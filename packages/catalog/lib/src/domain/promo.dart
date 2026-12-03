/// What a tap on a promo does (tasks 5.3): open a vendor's page, or put
/// a promo code to work in the cart.
sealed class PromoAction {
  const PromoAction();
}

class OpenVendorAction extends PromoAction {
  const OpenVendorAction(this.vendorId);
  final String vendorId;
}

class ApplyCodeAction extends PromoAction {
  const ApplyCodeAction(this.code);
  final String code;
}

/// A promo card in the home carousel (wireframe 1-home: badge, title,
/// subtitle; content is backend-driven, so fixtures carry both locales).
class Promo {
  const Promo({
    required this.badgeEn,
    required this.badgeAr,
    required this.titleEn,
    required this.titleAr,
    required this.subtitleEn,
    required this.subtitleAr,
    this.action,
  });

  final String badgeEn;
  final String badgeAr;
  final String titleEn;
  final String titleAr;
  final String subtitleEn;
  final String subtitleAr;

  /// Tap action; null means the card is not tappable.
  final PromoAction? action;

  /// Badge in the active locale.
  String badge(String languageCode) => languageCode == 'ar' ? badgeAr : badgeEn;

  /// Title in the active locale.
  String title(String languageCode) => languageCode == 'ar' ? titleAr : titleEn;

  /// Subtitle in the active locale.
  String subtitle(String languageCode) =>
      languageCode == 'ar' ? subtitleAr : subtitleEn;
}
