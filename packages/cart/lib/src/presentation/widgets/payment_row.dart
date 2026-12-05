import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// Payment method row (wireframe 3-checkout): cash on delivery is the
/// only v1 method, shown selected. A pickup order is paid at the branch, so
/// the line names the branch instead of the rider (0045).
class PaymentRow extends StatelessWidget {
  const PaymentRow({this.pickup = false, super.key});

  /// True when the customer collects the order: there is no rider to pay.
  final bool pickup;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pickup ? l10n.cashAtBranch : l10n.cashOnDelivery,
                  style: theme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  pickup ? l10n.payAtBranch : l10n.payTheRider,
                  style: theme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.radio_button_checked_rounded,
            color: AppColors.primary,
            size: AppIconSize.headerAction,
          ),
        ],
      ),
    );
  }
}
