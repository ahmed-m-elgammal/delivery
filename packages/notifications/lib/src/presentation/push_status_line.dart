import '../../l10n/notifications_localizations.dart';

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
      _ => l10n.pushStatusUpdated,
    };
