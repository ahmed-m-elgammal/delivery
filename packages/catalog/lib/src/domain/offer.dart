/// An announcement the admin dashboard publishes (offer_popups, 0047):
/// bilingual title and text, and an optional promo code to put to work.
class Offer {
  const Offer({
    required this.id,
    required this.titleEn,
    required this.titleAr,
    required this.bodyEn,
    required this.bodyAr,
    this.promoCode,
  });

  final String id;
  final String titleEn;
  final String titleAr;
  final String bodyEn;
  final String bodyAr;

  /// Shown text; the cart still prices the code on the server.
  final String? promoCode;

  String title(String languageCode) => languageCode == 'ar' ? titleAr : titleEn;

  String body(String languageCode) => languageCode == 'ar' ? bodyAr : bodyEn;
}
