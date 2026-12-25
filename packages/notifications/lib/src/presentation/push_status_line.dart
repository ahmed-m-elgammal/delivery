import '../../l10n/notifications_localizations.dart';
import '../domain/push_message.dart';

/// The words for a status code, from the app's own strings. An unknown code
/// (a step added later) gets the generic line, so a push is never blank.
String pushStatusLine(NotificationsLocalizations l10n, String statusCode) =>
    switch (statusCode) {
      'placed' => l10n.pushStatusPlaced,
      'accepted' => l10n.pushStatusAccepted,
      'preparing' => l10n.pushStatusPreparing,
      'ready' => l10n.pushStatusReady,
      'picked_up' => l10n.pushStatusPickedUp,
      'on_the_way' => l10n.pushStatusOnTheWay,
      'delivered' => l10n.pushStatusDelivered,
      'cancelled' => l10n.pushStatusCancelled,
      'rejected' => l10n.pushStatusRejected,
      'ready_for_pickup' => l10n.pushStatusReadyForPickup,
      'collected' => l10n.pushStatusCollected,
      // a bag of a multi-vendor order arrived while the order is still running
      // (0162): the customer hears about it before the last bag lands
      'part_delivered' => l10n.pushStatusPartDelivered,
      _ => l10n.pushStatusUpdated,
    };

/// The words for one push, from the app's own strings. A second bag says what
/// landed on the rider; every other push is a status code, and an unknown one
/// gets the generic line, so a push is never blank.
String pushLine(NotificationsLocalizations l10n, PushMessage message) =>
    switch (message.type) {
      PushMessage.riderSecondBagType => l10n.pushStatusRiderSecondBag,
      PushMessage.riderAssignedType => l10n.pushStatusRiderAssigned,
      PushMessage.riderReadyType => l10n.pushStatusRiderReady,
      PushMessage.riderHeldType => l10n.pushStatusRiderHeld,
      PushMessage.riderPoolType => l10n.pushBodyNewOrder,
      // an announcement carries its own words, chosen by the server for this
      // phone; the app only falls back to a line of its own if they are missing
      PushMessage.announcementType =>
        message.body ?? message.title ?? l10n.pushStatusUpdated,
      _ => pushStatusLine(l10n, message.statusCode ?? ''),
    };
