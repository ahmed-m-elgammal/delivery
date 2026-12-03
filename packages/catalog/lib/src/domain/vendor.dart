/// A vendor shown on the home screen. Fixtures carry both names; the
/// backend will send the same pair.
class Vendor {
  const Vendor({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.categoryId,
    required this.rating,
    required this.etaMinutes,
    required this.deliveryFee,
  });

  final String id;
  final String nameEn;
  final String nameAr;
  final String categoryId;
  final double rating;
  final int etaMinutes;

  /// In EGP; zero means free delivery.
  final double deliveryFee;

  /// Name in the active locale.
  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;

  /// Whole-pound fee display (no piasters in fixtures).
  String get feeAmount => deliveryFee.toStringAsFixed(0);
}
