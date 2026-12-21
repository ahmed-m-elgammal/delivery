import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// Payment method (Ali's reference, 17 Dec): a section title and the one method
/// v1 has, selected. Cash on delivery is the only value `orders.payment_method`
/// accepts, so there is no second row, no radio the customer can move and no
/// "coming soon" line: a method that does not work simply does not appear.
class PaymentMethodSection extends StatelessWidget {
  const PaymentMethodSection({
    this.pickup = false,
    this.balancePiasters,
    this.useBalance = false,
    this.balanceCovers = false,
    this.onUseBalance,
    super.key,
  });

  /// What his balance holds, when this build can read it. Null or zero draws
  /// no balance row at all: an option he cannot use is not an option.
  final int? balancePiasters;

  /// True when he picked the balance.
  final bool useBalance;

  /// True when the balance covers this order. The row is drawn disabled when
  /// it does not, with the amount he has, rather than hidden: money he can see
  /// and cannot use needs an explanation, not a disappearing act.
  final bool balanceCovers;

  final ValueChanged<bool>? onUseBalance;

  /// True when the customer collects the order: there is no rider to pay, so
  /// the row names the branch instead (0045).
  final bool pickup;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final language = Localizations.localeOf(context).languageCode;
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
          color: useBalance ? null : AppColors.primarySoft,
          onTap: useBalance ? null : () => onUseBalance?.call(false),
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
              Icon(
                useBalance
                    ? Icons.radio_button_unchecked_rounded
                    : Icons.radio_button_checked_rounded,
                color: AppColors.primary,
                size: AppIconSize.headerAction,
              ),
            ],
          ),
        ),
        if (balancePiasters != null && balancePiasters! > 0)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: AppCard(
              color: useBalance ? AppColors.primarySoft : null,
              onTap: balanceCovers ? () => onUseBalance?.call(true) : null,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.payWithBalance,
                          style: theme.titleMedium?.copyWith(
                            color: useBalance
                                ? AppColors.onPrimarySoft
                                : AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          l10n.balanceAmountLine(
                            l10n.moneyAmount(
                              AppNumberFormat.egpFromPiasters(
                                balancePiasters!,
                                language,
                              ),
                              l10n.currencyLabel,
                            ),
                          ),
                          style: theme.bodySmall?.copyWith(
                            color: useBalance
                                ? AppColors.onPrimarySoft
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    useBalance
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: balanceCovers
                        ? AppColors.primary
                        : AppColors.textSecondary,
                    size: AppIconSize.headerAction,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
