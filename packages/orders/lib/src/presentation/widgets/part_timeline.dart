import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/orders_localizations.dart';
import '../../domain/order_tracking.dart';
import '../order_labels.dart';

/// The per-vendor step timeline (wireframe 4-tracking): reached steps
/// with their times, the current step marked "now", future steps
/// outlined with a dash.
class PartTimeline extends StatelessWidget {
  const PartTimeline({required this.part, super.key});

  final OrderPartTracking part;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final reached = {for (final event in part.steps) event.step: event.at};
    final currentIndex = part.currentStep.index;
    return Column(
      children: [
        for (final step in OrderTrackingStep.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              children: [
                Icon(
                  step.index < currentIndex
                      ? Icons.check_circle
                      : step.index == currentIndex
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  size: AppIconSize.step,
                  color: step.index <= currentIndex
                      ? AppColors.primary
                      : AppColors.textSecondary,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    trackingStepLabel(l10n, step),
                    style: step.index == currentIndex
                        ? textTheme.titleSmall?.copyWith(
                            fontWeight: AppFontWeights.emphasis,
                          )
                        : step.index < currentIndex
                        ? textTheme.bodyMedium
                        : textTheme.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      reached.containsKey(step)
                          ? AppDateFormat.time(reached[step]!, languageCode)
                          : '—',
                      style: textTheme.bodySmall,
                    ),
                    if (step.index == currentIndex)
                      Text(
                        l10n.nowLabel,
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: AppFontWeights.emphasis,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
