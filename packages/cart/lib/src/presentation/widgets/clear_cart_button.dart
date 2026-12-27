import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// Empty the whole cart in one tap, after asking once.
///
/// Ali, 27 Dec: six items with no way out but unwinding them one at a time.
/// The button lives in two places - the top of the cart list and the order
/// summary next to the count - because those are the two places a customer
/// looks when the cart has become the problem.
///
/// The dialog names the count, so the tap cannot empty more than the customer
/// thinks is there, and nothing happens until Empty is pressed: Cancel, the
/// barrier, or a back press all leave the cart exactly as it was.
class ClearCartButton extends StatelessWidget {
  const ClearCartButton({
    required this.itemCount,
    required this.onClear,
    this.enabled = true,
    this.compact = false,
    super.key,
  });

  /// Units in the cart, shown in the question.
  final int itemCount;

  /// Empties the cart. Called only after the customer confirmed.
  final VoidCallback onClear;

  /// False while place_order is on the wire: an emptied cart in those seconds
  /// resets the key that protects a retry, and the order may already exist.
  final bool enabled;

  /// The summary's version sits in a title row, so it is a plain text action
  /// rather than a full-width button.
  final bool compact;

  Future<void> _ask(BuildContext context) async {
    final l10n = CartLocalizations.of(context);
    final empty = await AppDialog.show<bool>(
      context,
      title: l10n.emptyCartConfirmTitle,
      body: l10n.emptyCartConfirmBody(itemCount),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancelAction),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          // destructive, so the confirm carries the app's error colour - the
          // same treatment the address delete confirmation uses
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: Text(l10n.emptyCartConfirmAction),
        ),
      ],
    );
    if (empty == true) onClear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: compact
          ? TextButton(
              onPressed: enabled ? () => _ask(context) : null,
              child: Text(l10n.clearCart),
            )
          : AppButton(
              kind: AppButtonKind.text,
              label: l10n.clearCart,
              onPressed: enabled ? () => _ask(context) : null,
            ),
    );
  }
}
