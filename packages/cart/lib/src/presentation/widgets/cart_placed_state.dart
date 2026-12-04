import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// The success state after an order is placed: the order number and the one
/// action that leaves the screen (tasks 5.24, N3/N4).
class CartPlacedState extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    // live region so screen readers announce the success (N4)
    return Semantics(
      container: true,
      liveRegion: true,
      child: AppEmptyState(
        icon: Icons.check_circle_outline,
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
