/// Live status of a vendor on the home list (wireframe 1-home:
/// Open / Busy / Closed pill on each card).
enum VendorStatus { open, busy, closed }

/// A vendor shown on the home screen. Fixtures carry both names and a
/// pre-rendered hours line; the backend will send the same pairs plus
/// structured hours.
class Vendor {
  const Vendor({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.categoryId,
    required this.etaMinMinutes,
    required this.etaMaxMinutes,
    required this.deliveryFeePiasters,
    required this.status,
    required this.hoursLineEn,
    required this.hoursLineAr,
  });

  final String id;
  final String nameEn;
  final String nameAr;

  /// Vendor type, one of the home category ids (restaurants, markets,
  /// supermarkets, stores).
  final String categoryId;

  final int etaMinMinutes;
  final int etaMaxMinutes;

  /// Integer piasters, never a float (the repo money rule). Format for
  /// display with AppNumberFormat.egpFromPiasters, never ad hoc.
  final int deliveryFeePiasters;

  final VendorStatus status;

  /// Display line such as "Open 9:00 AM - 11:00 PM" or "Opens 7:00 AM".
  final String hoursLineEn;
  final String hoursLineAr;

  /// Name in the active locale.
  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;

  /// Hours line in the active locale.
  String hoursLine(String languageCode) =>
      languageCode == 'ar' ? hoursLineAr : hoursLineEn;
}
