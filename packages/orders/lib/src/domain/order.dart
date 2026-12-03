/// Order lifecycle states the UI renders as localized labels
/// (MVVM audit A10: codes + ARB, never pre-rendered strings).
enum OrderStatus { preparing, onTheWay, delivered }

/// Payment methods the UI renders as localized labels.
enum PaymentMethod { cashOnDelivery }

/// The in-flight order card at the top of the home screen
/// (wireframe 1-home: "Order #1042 · Preparing" with a Track action).
class ActiveOrderSummary {
  const ActiveOrderSummary({
    required this.displayId,
    required this.status,
    required this.vendorCount,
    required this.itemCount,
    required this.payment,
    this.totalPiasters,
  });

  /// Human-facing order number, no hash (the widget adds it).
  final String displayId;
  final OrderStatus status;
  final int vendorCount;
  final int itemCount;
  final PaymentMethod payment;

  /// Integer piasters, never a float (the repo money rule). Set on the
  /// orders screen, whose meta line shows the total; null on home,
  /// where the meta line shows the payment method instead.
  final int? totalPiasters;
}

/// The "Your last order" card with the Order again action.
class LastOrderSummary {
  const LastOrderSummary({
    required this.vendorNameEn,
    required this.vendorNameAr,
    required this.itemCount,
    required this.totalPiasters,
    required this.deliveredOn,
  });

  /// Vendor names are backend content and arrive localized.
  final String vendorNameEn;
  final String vendorNameAr;
  final int itemCount;

  /// Integer piasters, never a float (the repo money rule).
  final int totalPiasters;

  /// Delivery date; the view formats it via AppDateFormat.
  final DateTime deliveredOn;

  /// Vendor name in the active locale.
  String vendorName(String languageCode) =>
      languageCode == 'ar' ? vendorNameAr : vendorNameEn;
}

/// One past order on the orders screen (wireframe 6-orders: vendor,
/// Delivered pill, date · items · total, optional note, Order again).
class PastOrderSummary {
  const PastOrderSummary({
    required this.vendorNameEn,
    required this.vendorNameAr,
    required this.date,
    required this.itemCount,
    required this.totalPiasters,
    this.noteEn,
    this.noteAr,
  });

  /// Vendor names are backend content and arrive localized.
  final String vendorNameEn;
  final String vendorNameAr;

  /// Order date; the view formats it via AppDateFormat.
  final DateTime date;
  final int itemCount;

  /// Integer piasters, never a float (the repo money rule).
  final int totalPiasters;

  /// Optional backend-rendered note, such as an unavailable-item
  /// refund; arrives localized like promo strings (51996583).
  final String? noteEn;
  final String? noteAr;

  /// Vendor name in the active locale.
  String vendorName(String languageCode) =>
      languageCode == 'ar' ? vendorNameAr : vendorNameEn;

  /// Note in the active locale, null when there is none.
  String? note(String languageCode) => languageCode == 'ar' ? noteAr : noteEn;
}
