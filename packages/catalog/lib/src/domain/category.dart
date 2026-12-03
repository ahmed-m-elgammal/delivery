/// A browse category on the home screen. Fixtures carry both names;
/// the backend will send the same pair.
class Category {
  const Category({
    required this.id,
    required this.nameEn,
    required this.nameAr,
  });

  final String id;
  final String nameEn;
  final String nameAr;

  /// Name in the active locale.
  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;
}
