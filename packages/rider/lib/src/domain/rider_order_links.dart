import 'package:flutter/foundation.dart';

import 'rider_account.dart';

/// What an order screen can open: the dialler, and any link the device can
/// open - a stop's route in its maps app, or a WhatsApp chat.
///
/// One object rather than two parameters, because a build either has a launcher
/// or it does not: a side that is null hides that control, so no button is
/// drawn that opens nothing.
class RiderOrderLinks {
  const RiderOrderLinks({this.call, this.open});

  /// Dials a phone number.
  final void Function(String phone)? call;

  /// Opens a link in the device: a maps route, or the `wa.me` chat beside the
  /// call button.
  final void Function(Uri link)? open;

  /// The action behind the order screen's help button: a chat with support
  /// about [message], which carries the order number. Null when this build has
  /// no launcher or the dashboard configured no number, so the button is not
  /// drawn rather than opening nothing.
  VoidCallback? help(String message, RiderSupport? support) {
    final openLink = open;
    final link = support?.whatsappLink(message);
    if (openLink == null || link == null) return null;
    return () => openLink(link);
  }
}
