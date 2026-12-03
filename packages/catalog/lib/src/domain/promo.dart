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
  });

  final String badgeEn;
  final String badgeAr;
  final String titleEn;
  final String titleAr;
  final String subtitleEn;
  final String subtitleAr;

  /// Badge in the active locale.
  String badge(String languageCode) => languageCode == 'ar' ? badgeAr : badgeEn;

  /// Title in the active locale.
  String title(String languageCode) => languageCode == 'ar' ? titleAr : titleEn;

  /// Subtitle in the active locale.
  String subtitle(String languageCode) =>
      languageCode == 'ar' ? subtitleAr : subtitleEn;
}
