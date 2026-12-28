import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// The cart could not be written to this phone.
///
/// The lines are gone from the screen either way; what did not happen is the
/// device copy. Without this line the cart the customer emptied comes back on
/// the next launch and nothing ever said it would - which is the one outcome
/// the clear exists to prevent. Drawn above the list, and above the empty
/// state, because the clear that emptied the screen is exactly the write that
/// failed.
class CartStoreWriteNotice extends StatelessWidget {
  const CartStoreWriteNotice({required this.onRetry, super.key});

  /// Writes the cart to the device again.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.cartNotSavedOnDevice,
              style: theme.bodySmall?.copyWith(color: AppColors.error),
            ),
          ),
          AppButton(
            kind: AppButtonKind.text,
            label: l10n.cartNotSavedRetry,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}
