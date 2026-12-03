import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// Payment method row (wireframe 3-checkout): cash on delivery is the
/// only v1 method, shown selected.
class PaymentRow extends StatelessWidget {
  const PaymentRow({super.key});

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
                Text(l10n.cashOnDelivery, style: theme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.payTheRider,
                  style: theme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.radio_button_checked,
            color: AppColors.primary,
            size: AppIconSize.headerAction,
          ),
        ],
      ),
    );
  }
}
