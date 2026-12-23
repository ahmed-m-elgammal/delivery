import 'package:core/core.dart';

import '../../l10n/orders_localizations.dart';
import '../domain/order.dart';
import '../domain/order_tracking.dart';

/// Localized label for the order's current step code (MVVM audit A10).
/// The code is data (`status_steps.code`), so this reuses the step labels
/// and falls back to the code itself when the dashboard adds a step the
/// app has no string for yet.
String orderStatusLabel(OrdersLocalizations l10n, String statusCode) =>
    switch (statusCode) {
      'placed' => l10n.stepPlaced,
      'accepted' => l10n.stepAccepted,
      'preparing' => l10n.stepPreparing,
      'ready' || 'ready_for_pickup' => l10n.stepReady,
      'picked_up' => l10n.stepPickedUp,
      'on_the_way' => l10n.stepOnTheWay,
      'delivered' => l10n.stepDelivered,
      'cancelled' => l10n.stepCancelled,
      'rejected' => l10n.stepRejected,
      'refused' => l10n.stepRefused,
      _ => statusCode,
    };

/// Localized label for a payment method code.
String paymentMethodLabel(OrdersLocalizations l10n, PaymentMethod method) =>
    switch (method) {
      PaymentMethod.cashOnDelivery => l10n.paymentCashOnDelivery,
      PaymentMethod.prepaid => l10n.paymentPrepaid,
    };

/// Localized label for a tracking step, looked up by its config text
/// key (`status_steps.text_key`, tasks 0.9). The database seeds keys
/// as `status.<code>` (0005_status.sql); fixtures use the older
/// `order_step_<code>` shape, so both are accepted. A key the app has
/// no string for yet (a step the dashboard added) falls back to the
/// step code so the timeline never shows a blank row.
String trackingStepLabel(OrdersLocalizations l10n, OrderStatusStep step) =>
    switch (_stepKeyName(step.textKey)) {
      'placed' => l10n.stepPlaced,
      'accepted' => l10n.stepAccepted,
      'preparing' => l10n.stepPreparing,
      'ready' => l10n.stepReady,
      'ready_for_pickup' => l10n.stepReadyForPickup,
      'collected' => l10n.stepCollected,
      'picked_up' => l10n.stepPickedUp,
      'on_the_way' => l10n.stepOnTheWay,
      'delivered' => l10n.stepDelivered,
      'cancelled' => l10n.stepCancelled,
      'rejected' => l10n.stepRejected,
      'refused' => l10n.stepRefused,
      _ => step.code,
    };

/// The step name inside a text key, whichever prefix it carries.
String _stepKeyName(String textKey) {
  for (final prefix in const ['status.', 'order_step_']) {
    if (textKey.startsWith(prefix)) return textKey.substring(prefix.length);
  }
  return textKey;
}

/// "1 item" / "2 items" with locale digits and plural forms.
String itemCountText(
  OrdersLocalizations l10n,
  int count,
  String languageCode,
) => l10n.itemCountLabel(count, AppNumberFormat.integer(count, languageCode));

/// "1 vendor" / "2 vendors" with locale digits and plural forms.
String vendorCountText(
  OrdersLocalizations l10n,
  int count,
  String languageCode,
) => l10n.vendorCountLabel(count, AppNumberFormat.integer(count, languageCode));

/// The words for a refusal reason code (0212), in the customer's own voice. A
/// code this build has no string for falls back to the code itself rather than
/// an empty line, the way every other server-supplied code is drawn here.
String refusalReasonLabel(OrdersLocalizations l10n, String code) =>
    switch (code) {
      'wrong_item' => l10n.refusalReasonWrongItem,
      'missing_item' => l10n.refusalReasonMissingItem,
      'damaged' => l10n.refusalReasonDamaged,
      'cold_or_not_as_described' => l10n.refusalReasonColdOrNotAsDescribed,
      'late_past_promise' => l10n.refusalReasonLatePastPromise,
      'changed_mind' => l10n.refusalReasonChangedMind,
      'no_answer_at_the_door' => l10n.refusalReasonNoAnswer,
      'wrong_address' => l10n.refusalReasonWrongAddress,
      'rider_never_arrived' => l10n.refusalReasonRiderNeverArrived,
      _ => code,
    };
