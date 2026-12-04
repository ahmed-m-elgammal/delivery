import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// Where a pickup order is collected from (0045, 0046): the branch name and
/// the street and building, which is what a customer needs to arrive. The
/// branch is the same one `place_order` picks, so the card and the order
/// cannot disagree.
class PickupPointCard extends StatelessWidget {
  const PickupPointCard({
    required this.branchName,
    required this.branchAddress,
    super.key,
  });

  final String branchName;

  /// Street and building, as the backend stores it; empty when the branch has
  /// no address on file, and then only the name is shown.
  final String branchAddress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final l10n = CartLocalizations.of(context);
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.storefront_outlined,
            color: AppColors.primary,
            size: AppIconSize.headerAction,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.pickupPointLabel.toUpperCase(),
                  style: theme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(branchName, style: theme.titleMedium),
                if (branchAddress.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    branchAddress,
                    style: theme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
