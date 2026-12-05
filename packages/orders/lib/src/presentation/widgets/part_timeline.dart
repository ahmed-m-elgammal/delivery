import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/orders_localizations.dart';
import '../../domain/order_tracking.dart';
import '../order_labels.dart';
import 'pulsing_step_dot.dart';
import 'timeline_connector.dart';

/// The per-vendor step timeline (wireframe 4-tracking), drawn from the
/// part's flow config: icons joined by a connector, reached steps with
/// times, the current step marked "now". A cancelled or rejected part
/// ends on that step in the error color.
class PartTimeline extends StatelessWidget {
  const PartTimeline({required this.part, super.key});

  final OrderPartTracking part;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final steps = part.timeline;
    final current = part.currentStep;
    final stopped = part.isStopped;
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          () {
            final step = steps[i];
            final isCurrent = step.code == current.code;
            final reachedAt = part.reachedAt(step.code);
            final reached = reachedAt != null || isCurrent;
            final isLast = i == steps.length - 1;
            final color = stopped && isCurrent
                ? AppColors.error
                : reached
                ? AppColors.primary
                : AppColors.textSecondary;
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    children: [
                      PulsingStepDot(
                        // a finished part sits still (the doc on the dot)
                        active: isCurrent && !stopped && !part.isFinished,
                        child: Icon(
                          stopped && isCurrent
                              ? Icons.cancel_rounded
                              : reached && !isCurrent
                              ? Icons.check_circle_rounded
                              : isCurrent
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          size: AppIconSize.step,
                          color: color,
                        ),
                      ),
                      if (!isLast)
                        Expanded(
                          child: TimelineConnector(
                            filled: reached && !isCurrent,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Text(
                        trackingStepLabel(l10n, step),
                        style: isCurrent
                            ? textTheme.titleSmall?.copyWith(
                                fontWeight: AppFontWeights.emphasis,
                              )
                            : textTheme.bodyMedium?.copyWith(
                                color: reached ? null : AppColors.textSecondary,
                              ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          reachedAt != null
                              ? AppDateFormat.time(reachedAt, languageCode)
                              : '—',
                          style: textTheme.bodySmall,
                        ),
                        // "now" only while the part is still moving: a
                        // finished part shows just when it got there
                        if (isCurrent && !stopped && !part.isFinished)
                          Text(
                            l10n.nowLabel,
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: AppFontWeights.emphasis,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }(),
      ],
    );
  }
}
