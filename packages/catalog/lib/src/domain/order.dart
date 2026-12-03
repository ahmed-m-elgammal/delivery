/// The in-flight order card at the top of the home screen
/// (wireframe 1-home: "Order #1042 · Preparing" with a Track action).
class ActiveOrderSummary {
  const ActiveOrderSummary({
    required this.displayId,
    required this.statusEn,
    required this.statusAr,
    required this.vendorCount,
    required this.itemCount,
    required this.paymentEn,
    required this.paymentAr,
    this.totalPiasters,
  });

  /// Human-facing order number, no hash (the widget adds it).
  final String displayId;
  final String statusEn;
  final String statusAr;
  final int vendorCount;
  final int itemCount;
  final String paymentEn;
  final String paymentAr;

  /// Integer piasters, never a float (the repo money rule). Set on the
  /// orders screen, whose meta line shows the total; null on home,
  /// where the meta line shows the payment method instead.
  final int? totalPiasters;

  /// Status in the active locale.
  String status(String languageCode) =>
      languageCode == 'ar' ? statusAr : statusEn;

  /// Payment method in the active locale.
  String payment(String languageCode) =>
      languageCode == 'ar' ? paymentAr : paymentEn;
}

/// The "Your last order" card with the Order again action.
class LastOrderSummary {
  const LastOrderSummary({
    required this.vendorNameEn,
    required this.vendorNameAr,
    required this.itemCount,
    required this.totalPiasters,
    required this.deliveredEn,
    required this.deliveredAr,
  });

  final String vendorNameEn;
  final String vendorNameAr;
  final int itemCount;

  /// Integer piasters, never a float (the repo money rule).
  final int totalPiasters;

  /// Display date such as "12 Nov" / "12 نوفمبر".
  final String deliveredEn;
  final String deliveredAr;

  /// Vendor name in the active locale.
  String vendorName(String languageCode) =>
      languageCode == 'ar' ? vendorNameAr : vendorNameEn;

  /// Delivered date in the active locale.
  String delivered(String languageCode) =>
      languageCode == 'ar' ? deliveredAr : deliveredEn;
}

/// One past order on the orders screen (wireframe 6-orders: vendor,
/// Delivered pill, date · items · total, optional note, Order again).
class PastOrderSummary {
  const PastOrderSummary({
    required this.vendorNameEn,
    required this.vendorNameAr,
    required this.dateEn,
    required this.dateAr,
    required this.itemCount,
    required this.totalPiasters,
    this.noteEn,
    this.noteAr,
  });

  final String vendorNameEn;
  final String vendorNameAr;

  /// Display date such as "28 Nov" / "28 نوفمبر".
  final String dateEn;
  final String dateAr;
  final int itemCount;

  /// Integer piasters, never a float (the repo money rule).
  final int totalPiasters;

  /// Optional note, such as an unavailable-item refund.
  final String? noteEn;
  final String? noteAr;

  /// Vendor name in the active locale.
  String vendorName(String languageCode) =>
      languageCode == 'ar' ? vendorNameAr : vendorNameEn;

  /// Date in the active locale.
  String date(String languageCode) => languageCode == 'ar' ? dateAr : dateEn;

  /// Note in the active locale, null when there is none.
  String? note(String languageCode) =>
      languageCode == 'ar' ? noteAr : noteEn;
}
