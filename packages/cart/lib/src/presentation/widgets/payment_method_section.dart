import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// Payment method (Ali's reference, 17 Dec): a section title and the one method
/// v1 has, selected. Cash on delivery is the only value `orders.payment_method`
/// accepts, so there is no second row, no radio the customer can move and no
/// "coming soon" line: a method that does not work simply does not appear.
class PaymentMethodSection extends StatelessWidget {
  const PaymentMethodSection({this.pickup = false, super.key});

  /// True when the customer collects the order: there is no rider to pay, so
  /// the row names the branch instead (0045).
  final bool pickup;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(
              Icons.credit_card_rounded,
              size: AppIconSize.headerAction,
              color: AppColors.primary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              l10n.paymentMethodTitle,
              style: theme.titleMedium?.copyWith(
                fontWeight: AppFontWeights.emphasis,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          color: AppColors.primarySoft,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pickup ? l10n.cashAtBranch : l10n.cashOnDelivery,
                      style: theme.titleMedium?.copyWith(
                        color: AppColors.onPrimarySoft,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      pickup ? l10n.payAtBranch : l10n.payTheRider,
                      style: theme.bodySmall?.copyWith(
                        color: AppColors.onPrimarySoft,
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
        ),
      ],
    );
  }
}
