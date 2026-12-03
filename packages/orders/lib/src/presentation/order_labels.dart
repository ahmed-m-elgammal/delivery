import 'package:core/core.dart';

import '../../l10n/orders_localizations.dart';
import '../domain/order.dart';
import '../domain/order_tracking.dart';

/// Localized label for an order status code (MVVM audit A10).
String orderStatusLabel(OrdersLocalizations l10n, OrderStatus status) =>
    switch (status) {
      OrderStatus.preparing => l10n.orderStatusPreparing,
      OrderStatus.onTheWay => l10n.orderStatusOnTheWay,
      OrderStatus.delivered => l10n.orderStatusDelivered,
    };

/// Localized label for a payment method code.
String paymentMethodLabel(OrdersLocalizations l10n, PaymentMethod method) =>
    switch (method) {
      PaymentMethod.cashOnDelivery => l10n.paymentCashOnDelivery,
    };

/// Localized label for a tracking step, looked up by its config text
/// key (`status_steps.text_key`, tasks 0.9). A key the app has no
/// string for yet (a step the dashboard added) falls back to the step
/// code so the timeline never shows a blank row.
String trackingStepLabel(OrdersLocalizations l10n, OrderStatusStep step) =>
    switch (step.textKey) {
      'order_step_placed' => l10n.stepPlaced,
      'order_step_accepted' => l10n.stepAccepted,
      'order_step_preparing' => l10n.stepPreparing,
      'order_step_ready' => l10n.stepReady,
      'order_step_ready_for_pickup' => l10n.stepReadyForPickup,
      'order_step_collected' => l10n.stepCollected,
      'order_step_picked_up' => l10n.stepPickedUp,
      'order_step_on_the_way' => l10n.stepOnTheWay,
      'order_step_delivered' => l10n.stepDelivered,
      'order_step_cancelled' => l10n.stepCancelled,
      'order_step_rejected' => l10n.stepRejected,
      _ => step.code,
    };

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
