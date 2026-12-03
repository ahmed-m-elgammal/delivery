import '../../l10n/orders_localizations.dart';
import '../domain/order.dart';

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
