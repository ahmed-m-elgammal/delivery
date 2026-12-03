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

/// Localized label for a tracking step code (tasks 5.12, A10).
String trackingStepLabel(OrdersLocalizations l10n, OrderTrackingStep step) =>
    switch (step) {
      OrderTrackingStep.placed => l10n.stepPlaced,
      OrderTrackingStep.accepted => l10n.stepAccepted,
      OrderTrackingStep.preparing => l10n.stepPreparing,
      OrderTrackingStep.ready => l10n.stepReady,
      OrderTrackingStep.pickedUp => l10n.stepPickedUp,
      OrderTrackingStep.onTheWay => l10n.stepOnTheWay,
      OrderTrackingStep.delivered => l10n.stepDelivered,
    };
