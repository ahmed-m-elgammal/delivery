import 'vendor.dart';

/// One card on home's browse row: a vendor kind.
///
/// The kinds are data, not a list in the app. Every `vendor_types` row that
/// has at least one vendor open right now becomes one card, in the table's
/// own sort order; a kind no open vendor carries does not appear at all
/// (Ali, 25 Dec 2026). The app only says how a kind is worded and drawn.
class VendorKind {
  const VendorKind({
    required this.code,
    required this.codes,
    required this.nameEn,
    required this.nameAr,
  });

  /// The kind's name in the app: its `vendor_types.code` for a kind of its
  /// own, and the shared name for a group of codes. It is also the name of
  /// the kind's badge picture (`assets/kinds/<code>.png`), so a new kind
  /// needs its `vendor_types` row and its badge and nothing else.
  final String code;

  /// Every `vendor_types.code` this card stands for. The market codes share
  /// one card: one label, one badge, and a tap that shows all of them.
  final List<String> codes;

  /// The table's own name, which is what a kind the app has no label for yet
  /// is called. Both languages, because the row carries both.
  final String nameEn;
  final String nameAr;

  /// True when [vendor] is one of the kinds this card stands for, whether the
  /// shop is open or closed: the card filters the list it belongs to.
  bool covers(Vendor vendor) => codes.contains(vendor.typeCode);

  /// The table's own name in the reader's language.
  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;
}
