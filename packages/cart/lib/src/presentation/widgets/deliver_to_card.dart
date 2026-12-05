import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// Delivery address card at the top of the cart (wireframe 3-checkout:
/// "Deliver to" + address + ETA, Change on the trailing side). Change
/// is a no-op until the location module lands, so it renders disabled
/// (MVVM audit A14 convention).
class DeliverToCard extends StatelessWidget {
  const DeliverToCard({
    required this.addressLine,
    required this.etaLine,
    super.key,
  });

  /// Already-localized fixture address (location module later).
  final String addressLine;

  /// Already-localized ETA line under the address.
  final String etaLine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final l10n = CartLocalizations.of(context);
    return AppCard(
      child: Row(
        children: [
          const Icon(
            Icons.location_on_rounded,
            color: AppColors.primary,
            size: AppIconSize.headerAction,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.deliverTo.toUpperCase(),
                  style: theme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                AppBidiText(addressLine, style: theme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  etaLine,
                  style: theme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            l10n.changeAddress,
            style: theme.titleSmall?.copyWith(
              color: AppColors.textSecondary,
              decoration: TextDecoration.underline,
            ),
          ),
        ],
      ),
    );
  }
}
