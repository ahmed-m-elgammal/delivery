import 'branch_hours.dart';
import 'contact_links.dart';
import 'customer_text.dart';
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
    required this.phones,
    required this.sections,
    required this.products,
    this.hours = const [],
    this.closure,
    this.showBranchName = false,
    this.branchNameEn = '',
    this.branchNameAr = '',
  });

  final Vendor vendor;

  /// Area line such as "El Salam St" / "شارع السلام".
  final String addressEn;
  final String addressAr;

  /// The branch's numbers as the vendor typed them, in stored order. Every
  /// one is shown; a number this app cannot build a link for still reads on
  /// the page, it just gets no Call or WhatsApp button (contact_links.dart).
  final List<String> phones;

  /// The branch's week, as the server sent it (0163). Empty when the branch
  /// has written no hours, and the page then says nothing about them.
  final List<OpeningWindow> hours;

  /// A holiday or one-off closure running now, when there is one.
  final BranchClosure? closure;

  /// True when the vendor has more than one active branch, so the page names
  /// the branch its hours and contact details belong to instead of presenting
  /// one branch as the whole vendor.
  final bool showBranchName;
  final String branchNameEn;
  final String branchNameAr;

  /// Menu sections without the synthetic "all" tab; the view adds it.
  final List<MenuSection> sections;
  final List<Product> products;

  /// Between two phone numbers on the page ("0100 · 0233"). Punctuation only,
  /// kept in one named place; both languages read it the same way.
  static const String phoneSeparator = ' · ';

  /// Branch name in the active locale, empty when the vendor has one branch.
  String branchName(String languageCode) =>
      languageCode == 'ar' ? branchNameAr : branchNameEn;

  /// The branch as the hours heading names it, or null when there is nothing
  /// to add: no branch name, or the branch is named after the vendor itself,
  /// which would print the same name twice on one page.
  String? branchLabel(String languageCode) {
    if (!showBranchName) return null;
    final label = branchName(languageCode).trim();
    if (label.isEmpty) return null;
    return _sameName(label, vendor.name(languageCode)) ? null : label;
  }

  /// Address in the active locale, without the notes we wrote to ourselves
  /// (customer_text.dart). Empty when the branch has no address we can show.
  String address(String languageCode) =>
      customerText(languageCode == 'ar' ? addressAr : addressEn);

  /// The first stored number, or empty when the branch has none.
  String get phone => phones.isEmpty ? '' : phones.first;

  /// The numbers a Call or WhatsApp button can act on: empty when the branch
  /// has no number, or only numbers this app cannot dial. The page offers no
  /// button for the rest, so a tap can never do nothing.
  List<String> get dialablePhones => [
    for (final phone in phones)
      if (egyptE164(phone) != null) phone,
  ];
}

/// True when two names differ only in case and spacing: "Abu Tarek Restaurant"
/// and "abu tarek restaurant" are one name, and the page says it once.
bool _sameName(String a, String b) {
  final left = _nameKey(a);
  return left.isNotEmpty && left == _nameKey(b);
}

String _nameKey(String name) => name.toLowerCase().replaceAll(' ', '').trim();
