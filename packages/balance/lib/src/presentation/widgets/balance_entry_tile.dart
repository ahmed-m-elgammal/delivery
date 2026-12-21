import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/balance_localizations.dart';
import '../../domain/balance_statement.dart';
import '../balance_labels.dart';

/// One dated movement: what it was, when, and which way the money went.
class BalanceEntryTile extends StatelessWidget {
  const BalanceEntryTile({required this.entry, this.sent = false, super.key});

  final BalanceEntry entry;
  final bool sent;

  @override
  Widget build(BuildContext context) {
    final l10n = BalanceLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context).textTheme;
    final credit = entry.amountPiasters > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  balanceReasonText(l10n, entry, sent: sent),
                  style: theme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  AppDateFormat.dayMonth(entry.at, language),
                  style: theme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            balanceAmountText(entry, language, l10n.currencyLabel),
            // the sign and the figure are one number: read left to right in
            // both languages, so a credit never renders as "50+"
            textDirection: TextDirection.ltr,
            style: theme.titleMedium?.copyWith(
              fontWeight: AppFontWeights.emphasis,
              color: credit ? AppColors.success : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
