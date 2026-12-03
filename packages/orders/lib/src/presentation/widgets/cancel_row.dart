import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/orders_localizations.dart';

/// Cancel row (rules-v1 6.1, 6.4). Open: a red tappable row with the
/// window hint. Closed: a plain grey line with the reason, no tap.
class CancelRow extends StatelessWidget {
  const CancelRow({
    required this.available,
    required this.windowMinutes,
    required this.failed,
    required this.onCancel,
    super.key,
  });

  final bool available;
  final int windowMinutes;

  /// The last cancel call failed: show the inline error.
  final bool failed;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final content = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.cancelOrder,
            style: textTheme.titleSmall?.copyWith(
              color: available ? AppColors.error : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            available
                ? l10n.cancelAvailableHint(
                    AppNumberFormat.integer(windowMinutes, languageCode),
                  )
                : l10n.cancelUnavailable,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          if (failed) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.cancelFailed,
              style: textTheme.bodySmall?.copyWith(color: AppColors.error),
            ),
          ],
        ],
      ),
    );
    if (!available) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      onTap: onCancel,
      child: content,
    );
  }
}
