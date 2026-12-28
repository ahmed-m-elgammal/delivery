import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';
import 'cart_store_write_notice.dart';

/// The checkout with nothing in it: what an empty cart is, and where to go
/// instead.
///
/// Its own widget because it is not a step - the strip and the bar are both
/// hidden here - and because the screen is at the repo's line cap.
class CartEmptyState extends StatelessWidget {
  const CartEmptyState({
    required this.storeWriteFailed,
    required this.refreshing,
    required this.onRetryStoreWrite,
    required this.onBrowseVendors,
    super.key,
  });

  /// The last write of this cart to the device failed.
  final bool storeWriteFailed;

  /// The cart is re-reading itself from the device.
  final bool refreshing;

  final VoidCallback onRetryStoreWrite;

  /// Back to the shops; the screen's default pops the checkout.
  final VoidCallback onBrowseVendors;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    if (refreshing) return const Center(child: AppSpinner());
    return Column(
      children: [
        if (storeWriteFailed)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: CartStoreWriteNotice(onRetry: onRetryStoreWrite),
          ),
        Expanded(
          child: AppEmptyState(
            icon: Icons.shopping_cart_outlined,
            primaryAction: true,
            title: l10n.emptyCartTitle,
            message: l10n.emptyCartMessage,
            actionLabel: l10n.browseVendors,
            onAction: onBrowseVendors,
          ),
        ),
      ],
    );
  }
}
