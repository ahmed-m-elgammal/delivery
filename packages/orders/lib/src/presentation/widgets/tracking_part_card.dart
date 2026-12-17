import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/orders_localizations.dart';
import '../../domain/order_tracking.dart';
import '../order_labels.dart';
import 'pulsing_step_dot.dart';

/// One vendor part on the tracking screen (wireframe 4-tracking):
/// vendor name, items · total, and the part's status pill.
class TrackingPartCard extends StatelessWidget {
  const TrackingPartCard({required this.part, super.key});

  final OrderPartTracking part;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final step = part.currentStep;
    final tone = switch (step.kind) {
      OrderStepKind.normal when step.isTerminal => AppStatusTone.success,
      OrderStepKind.normal => AppStatusTone.inProgress,
      _ => AppStatusTone.danger,
    };
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  part.vendorName(languageCode),
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.partMeta(
                    itemCountText(l10n, part.itemCount, languageCode),
                    l10n.moneyAmount(
                      AppNumberFormat.egpFromPiasters(
                        part.totalPiasters,
                        languageCode,
                      ),
                      l10n.currencyEgp,
                    ),
                  ),
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                // A refused part says why, and what it means for the money, in
                // the customer's own words. Nothing to tap: they refused to the
                // rider in person, and this is the record of it (0212).
                if (part.refusal case final refusal?) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.partRefusedReason(
                      refusalReasonLabel(l10n, refusal.reasonCode),
                    ),
                    style: textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  Text(
                    refusal.chargedPiasters > 0
                        ? l10n.partRefusedCharged(
                            l10n.moneyAmount(
                              AppNumberFormat.egpFromPiasters(
                                refusal.chargedPiasters,
                                languageCode,
                              ),
                              l10n.currencyEgp,
                            ),
                          )
                        : l10n.partRefusedNoCharge,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          PulsingStepDot(
            active: tone == AppStatusTone.inProgress,
            child: AppStatusPill(
              label: trackingStepLabel(l10n, step),
              tone: tone,
            ),
          ),
        ],
      ),
    );
  }
}
