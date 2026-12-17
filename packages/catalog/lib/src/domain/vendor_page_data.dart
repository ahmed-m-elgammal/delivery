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
    this.otherBranchNamesEn = const [],
    this.otherBranchNamesAr = const [],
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

  /// The vendor's other active branches, in the active locale. They are what
  /// makes this branch's own name worth printing: a name two branches share
  /// tells the customer nothing.
  final List<String> otherBranchNamesEn;
  final List<String> otherBranchNamesAr;

  /// Menu sections without the synthetic "all" tab; the view adds it.
  final List<MenuSection> sections;
  final List<Product> products;

  /// Between two phone numbers on the page ("0100 · 0233"). Punctuation only,
  /// kept in one named place; both languages read it the same way.
  static const String phoneSeparator = ' · ';

  /// Branch name in the active locale, empty when the vendor has one branch.
  String branchName(String languageCode) =>
      languageCode == 'ar' ? branchNameAr : branchNameEn;

  /// The other branches' names in the active locale.
  List<String> otherBranchNames(String languageCode) => languageCode == 'ar'
      ? otherBranchNamesAr
      : otherBranchNamesEn;

  /// The branch as the hours heading names it, or null when there is nothing
  /// to add.
  ///
  /// A name is dropped when another branch carries the same one: it separates
  /// nothing, and the heading then reads the same for two different shops. A
  /// name is also dropped when the branch is the only one with a name and it is
  /// the vendor's own, because the heading would print the vendor twice. A
  /// multi-branch vendor whose branches each have their own name keeps it, even
  /// when that name contains the vendor's.
  String? branchLabel(String languageCode) {
    if (!showBranchName) return null;
    final label = branchName(languageCode).trim();
    if (label.isEmpty) return null;
    final others = [
      for (final name in otherBranchNames(languageCode))
        if (name.trim().isNotEmpty) name.trim(),
    ];
    if (others.any((name) => _sameName(name, label))) return null;
    if (others.isEmpty && _sameName(label, vendor.name(languageCode))) {
      return null;
    }
    return label;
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

/// Case, spacing and the Arabic spellings a name may differ by: the two
/// spaces a keyboard can produce, the alef forms, the tatweel a vendor may
/// stretch a name with, and the diacritics nobody types the same way twice.
String _nameKey(String name) {
  var key = name.toLowerCase();
  for (final pair in const [
    ['\u00a0', ' '],
    ['\u202f', ' '],
    ['\u0640', ''],
    ['\u0623', '\u0627'],
    ['\u0625', '\u0627'],
    ['\u0622', '\u0627'],
    ['\u0671', '\u0627'],
  ]) {
    key = key.replaceAll(pair[0], pair[1]);
  }
  return key.replaceAll(' ', '').trim();
}
