import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/orders_localizations.dart';

/// Cancel row (rules-v1 6.1, 6.4). Open: the window hint and a real button.
/// Closed: the reason alone, with no action name, so a closed window never
/// reads as a control that is missing or broken.
class CancelRow extends StatelessWidget {
  const CancelRow({
    required this.available,
    required this.cancelling,
    required this.windowMinutes,
    required this.failed,
    required this.onCancel,
    super.key,
  });

  final bool available;

  /// A cancel call is in flight. The button keeps its place and shows its
  /// spinner, so the card does not flip to the closed state mid-request.
  final bool cancelling;
  final int windowMinutes;

  /// The last cancel call failed: show the inline error.
  final bool failed;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;

    // Closed: the reason leads and the action is not named at all. A grey
    // card titled "Cancel order" with nothing to tap is what made a state
    // restriction look like a missing feature.
    if (!available && !cancelling) {
      return AppCard(
        child: Text(
          l10n.cancelUnavailable,
          style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.cancelAvailableHint(
              AppNumberFormat.integer(windowMinutes, languageCode),
            ),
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
          const SizedBox(height: AppSpacing.sm),
          // The one control: the same filled button the rest of the app uses,
          // not a tap target hidden inside a card.
          SizedBox(
            width: double.infinity,
            child: AppButton(
              label: l10n.cancelOrder,
              loading: cancelling,
              onPressed: onCancel,
            ),
          ),
        ],
      ),
    );
  }
}
