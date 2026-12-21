import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/balance_localizations.dart';

/// The balance itself, and the way out of it. The promise sits on the button's
/// own line: "24 to 48 hours" is the thing he is deciding about, not a note
/// under the screen.
class BalanceSummaryCard extends StatelessWidget {
  const BalanceSummaryCard({
    required this.balancePiasters,
    required this.onWithdraw,
    super.key,
  });

  final int balancePiasters;
  final VoidCallback? onWithdraw;

  @override
  Widget build(BuildContext context) {
    final l10n = BalanceLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.balanceSubtitle,
            style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          PriceLabel(
            amount: AppNumberFormat.egpFromPiasters(balancePiasters, language),
            currency: l10n.currencyLabel,
            large: true,
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: l10n.withdrawButton,
            onPressed: onWithdraw,
            leading: const Icon(Icons.account_balance_wallet_rounded),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.withdrawPromise,
            textAlign: TextAlign.center,
            style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
