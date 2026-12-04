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
  String get pushStatusPlaced => 'We got your order';

  @override
  String get pushStatusAccepted => 'Your order was accepted';

  @override
  String get pushStatusPreparing => 'Your order is being prepared';

  @override
  String get pushStatusReady => 'Your order is ready';

  @override
  String get pushStatusPickedUp => 'The rider picked up your order';

  @override
  String get pushStatusOnTheWay => 'Your order is on the way';

  @override
  String get pushStatusDelivered => 'Your order was delivered';

  @override
  String get pushStatusCancelled => 'Your order was cancelled';

  @override
  String get pushStatusRejected => 'The vendor could not take your order';

  @override
  String get pushStatusReadyForPickup => 'Your order is ready for pickup';

  @override
  String get pushStatusCollected => 'You collected your order';

  @override
  String get pushStatusUpdated => 'Your order has a new update';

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
