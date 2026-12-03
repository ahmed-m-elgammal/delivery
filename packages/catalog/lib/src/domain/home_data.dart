import 'category.dart';
import 'vendor.dart';

/// Everything the home screen renders.
class HomeData {
  const HomeData({
    required this.addressEn,
    required this.addressAr,
    required this.categories,
    required this.vendors,
  });

  /// Delivery address label (fixture until the location module lands).
  final String addressEn;
  final String addressAr;

  final List<Category> categories;
  final List<Vendor> vendors;

  /// Address in the active locale.
  String address(String languageCode) => languageCode == 'ar' ? addressAr : addressEn;
}
