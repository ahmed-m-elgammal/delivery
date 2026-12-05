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
    required this.onTrack,
    super.key,
  });

  /// The human-facing order number, already the backend's own.
  final String displayId;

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
    final l10n = CartLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    // live region so screen readers announce the success (N4)
    return Semantics(
      container: true,
      liveRegion: true,
      child: AppEmptyState(
        art: AppStateArt.success,
        title: l10n.orderPlacedTitle,
        message: l10n.orderPlacedMessage(
          AppNumberFormat.digitsOf(displayId, lang),
        ),
        actionLabel: l10n.orderPlacedTrack,
        // filled primary: this is the only way out (N3)
        primaryAction: true,
        onAction: onTrack,
      ),
    );
  }
}
