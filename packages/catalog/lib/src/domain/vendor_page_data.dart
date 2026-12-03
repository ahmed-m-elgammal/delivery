import 'product.dart';
import 'vendor.dart';

/// Everything the vendor page renders, in one fetch (wireframe
/// 2-vendor): the vendor, its address and phone lines, menu sections
/// and products.
class VendorPageData {
  const VendorPageData({
    required this.vendor,
    required this.addressEn,
    required this.addressAr,
    required this.phone,
    required this.sections,
    required this.products,
  });

  final Vendor vendor;

  /// Area line such as "El Salam St" / "شارع السلام".
  final String addressEn;
  final String addressAr;

  /// Display phone such as "0100 123 4567".
  final String phone;

  /// Menu sections without the synthetic "all" tab; the view adds it.
  final List<MenuSection> sections;
  final List<Product> products;

  /// Address in the active locale.
  String address(String languageCode) =>
      languageCode == 'ar' ? addressAr : addressEn;
}
