import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// The success state after an order is placed: the order number and the one
/// action that leaves the screen (tasks 5.24, N3/N4).
///
/// This is the celebration beat: the success haptic plays once, when the
/// placed state first appears, and the success art plays once and rests
/// (AppStateArtView is repeat: false). Rebuilds do not replay either.
class CartPlacedState extends StatefulWidget {
  const CartPlacedState({
    required this.displayId,
    required this.totalPiasters,
    required this.onTrack,
    this.quotedTotalPiasters,
    super.key,
  });

  /// The human-facing order number, already the backend's own.
  final String displayId;

  /// The total the server created the order for, read back from the order row.
  /// A cash customer reads here the number they will hand over.
  final int? totalPiasters;

  /// What checkout showed before the order was placed, so a total the server
  /// set differently is said out loud instead of passing silently.
  final int? quotedTotalPiasters;

  /// Opens tracking; the screen passes its own callback or pops.
  final VoidCallback onTrack;

  @override
  State<CartPlacedState> createState() => _CartPlacedStateState();
}

class _CartPlacedStateState extends State<CartPlacedState> {
  @override
  void initState() {
    super.initState();
    // one beat, at the moment the order is confirmed on screen
    AppHaptic.success.fire();
  }

  @override
  Widget build(BuildContext context) {
    final displayId = widget.displayId;
    final onTrack = widget.onTrack;
    final total = widget.totalPiasters;
    final quoted = widget.quotedTotalPiasters;
    final l10n = CartLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    // the server's number, never the one the client hoped for; the quote is
    // only named when it disagrees, and only as a warning, not as the amount
    final changed = total != null && quoted != null && total != quoted;
    final orderNumber = AppNumberFormat.digitsOf(displayId, lang);
    final amount = total == null
        ? null
        : l10n.moneyAmount(
            AppNumberFormat.egpFromPiasters(total, lang),
            l10n.currencyEgp,
          );
    final message = [
      amount == null
          ? l10n.orderPlacedMessage(orderNumber)
          : l10n.orderPlacedMessageWithTotal(orderNumber, amount),
      if (changed) l10n.orderPlacedTotalChanged,
    ].join('\n');
    // live region so screen readers announce the success (N4)
    return Semantics(
      container: true,
      liveRegion: true,
      child: AppEmptyState(
        art: AppStateArt.success,
        title: l10n.orderPlacedTitle,
        message: message,
        actionLabel: l10n.orderPlacedTrack,
        // filled primary: this is the only way out (N3)
        primaryAction: true,
        onAction: onTrack,
      ),
    );
  }
}
