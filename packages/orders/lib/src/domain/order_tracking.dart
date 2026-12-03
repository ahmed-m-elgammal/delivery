/// Order tracking (wireframe 4-tracking, tasks 5.12): the live status
/// screen. Status steps come from the status config (tasks 0.9: codes
/// + who can set them), rendered as localized labels, never
/// pre-rendered strings (MVVM audit A10).
library;

/// One step in a vendor part's lifecycle, in wireframe order.
enum OrderTrackingStep {
  placed,
  accepted,
  preparing,
  ready,
  pickedUp,
  onTheWay,
  delivered,
}

/// A step a vendor part has reached, with when it happened; future
/// steps are not listed - the view derives them from the step order.
class OrderStepEvent {
  const OrderStepEvent({required this.step, required this.at});

  final OrderTrackingStep step;

  /// When the step happened; the view formats it via AppDateFormat.
  final DateTime at;
}

/// One vendor part's tracking card and timeline (rules-v1 section 4:
/// one part per vendor, each with its own status).
class OrderPartTracking {
  const OrderPartTracking({
    required this.vendorNameEn,
    required this.vendorNameAr,
    required this.itemCount,
    required this.totalPiasters,
    required this.steps,
  });

  /// Vendor names are backend content and arrive localized.
  final String vendorNameEn;
  final String vendorNameAr;
  final int itemCount;

  /// Integer piasters, never a float (the repo money rule).
  final int totalPiasters;

  /// Steps already reached, in order; the last one is the part's
  /// current status.
  final List<OrderStepEvent> steps;

  /// The part's current step.
  OrderTrackingStep get currentStep => steps.last.step;

  /// Vendor name in the active locale.
  String vendorName(String languageCode) =>
      languageCode == 'ar' ? vendorNameAr : vendorNameEn;
}

/// Everything the tracking screen renders, in one fetch.
class OrderTrackingDetail {
  const OrderTrackingDetail({
    required this.displayId,
    required this.vendorCount,
    required this.itemCount,
    required this.totalPiasters,
    required this.etaEn,
    required this.etaAr,
    required this.parts,
  });

  /// Human-facing order number, rendered verbatim with a leading hash
  /// (the app's existing order-number convention; the Latin vs
  /// Arabic-Indic question is with Ali - decisions-log, PR #48 N5).
  final String displayId;
  final int vendorCount;
  final int itemCount;

  /// Integer piasters, never a float (the repo money rule).
  final int totalPiasters;

  /// Backend-rendered estimate line (Q-J: preparation plus travel
  /// time; the rule is not designed yet, so the fixture carries a
  /// plausible value). Arrives localized like promo strings
  /// (51996583): digits appear exactly as entered.
  final String etaEn;
  final String etaAr;

  /// One part per vendor (schema-v1).
  final List<OrderPartTracking> parts;

  /// The headline step: the least-advanced part's current step (an
  /// order is only as far along as its slowest part).
  OrderTrackingStep get overallStep {
    var index = parts.first.currentStep.index;
    for (final part in parts) {
      if (part.currentStep.index < index) index = part.currentStep.index;
    }
    return OrderTrackingStep.values[index];
  }

  /// Cancellation stays available until every vendor accepted
  /// (wireframe 4-tracking: "Not available after the vendor accepts").
  bool get cancelAvailable => overallStep == OrderTrackingStep.placed;

  /// Estimate in the active locale.
  String eta(String languageCode) => languageCode == 'ar' ? etaAr : etaEn;
}
