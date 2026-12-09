// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'notifications_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class NotificationsLocalizationsEn extends NotificationsLocalizations {
  NotificationsLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get pushTitleOrder => 'Your order';

  @override
  String get pushStatusPlaced => 'Received';

  @override
  String get pushStatusAccepted => 'Accepted';

  @override
  String get pushStatusPreparing => 'Being prepared';

  @override
  String get pushStatusReady => 'Ready';

  @override
  String get pushStatusPickedUp => 'Picked up';

  @override
  String get pushStatusOnTheWay => 'On the way';

  @override
  String get pushStatusDelivered => 'Delivered';

  @override
  String get pushStatusCancelled => 'Cancelled';

  @override
  String get pushStatusRejected => 'Declined';

  @override
  String get pushStatusReadyForPickup => 'Ready for pickup';

  @override
  String get pushStatusPartDelivered => 'Part of the order has arrived';

  @override
  String get pushStatusCollected => 'Collected';

  @override
  String get pushStatusUpdated => 'New update';

  @override
  String get pushStatusRiderSecondBag =>
      'Another bag is ready on the same order';

  @override
  String get pushStatusRiderAssigned => 'A new order is yours';

  @override
  String get pushStatusRiderReady => 'The food is ready for pickup';

  @override
  String get riderPushPromptTitle => 'Stay on top of the orders you carry';

  @override
  String get riderPushPromptBody =>
      'We will tell you when a second bag lands on an order you are carrying.';

  @override
  String get pushPromptTitle => 'Get order updates';

  @override
  String get pushPromptBody =>
      'We will tell you when your order is accepted, on the way and delivered.';

  @override
  String get pushPromptAllow => 'Turn on notifications';

  @override
  String get pushPromptLater => 'Not now';
}
