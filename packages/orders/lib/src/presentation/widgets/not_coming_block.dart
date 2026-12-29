import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/orders_localizations.dart';
import '../../domain/order_tracking.dart';
import '../order_labels.dart';

/// The food that is not coming (Ali, 29 Dec 2026).
///
/// Added to the tracking screen as it stands: nothing above or below it moves.
/// It draws only when a part is refused or rejected, and it answers the
/// question the rest of the screen was never asked - which shop said no, and
/// what that did to the money - without touching the headline, the meta line,
/// the tab strip or the bag cards.
///
/// It draws no steps of its own. A refused part's journey is still the tab
/// strip's job, exactly as it was before this block existed.
///
/// Every number here is the server's: the part's own `items_total` and, on the
/// money card below, `total_payable`. This widget adds nothing up and names no
/// difference, which is why the copy says what happened to the part and never
/// prints an amount that "came off".
class NotComingBlock extends StatelessWidget {
  const NotComingBlock({required this.order, super.key});

  final OrderTrackingDetail order;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final parts = order.partsNotComing;
    if (parts.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.trackingNotComing,
          style: textTheme.titleMedium?.copyWith(
            fontWeight: AppFontWeights.emphasis,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final part in parts) ...[
          _NotComingCard(part: part),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

/// One shop whose food is not coming: who it was, what it was worth, why, and
/// what that did to the money.
///
/// The money sentence is chosen by what the refusal actually charged, because
/// the two halves have to agree: a part the customer was charged for cannot
/// also be described as off the total, or the card says two opposite things in
/// two lines. A shop rejection has no decision row at all (0212 only writes one
/// for a refusal at the door), so it takes the plain sentence.
class _NotComingCard extends StatelessWidget {
  const _NotComingCard({required this.part});

  final OrderPartTracking part;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final refusal = part.refusal;
    final charged = refusal?.chargedPiasters ?? 0;
    String money(int piasters) => l10n.moneyAmount(
      AppNumberFormat.egpFromPiasters(piasters, languageCode),
      l10n.currencyEgp,
    );
    return AppCard(
      // the same card as the ones above, told apart by its edge rather than a
      // shadow: it is one step quieter than the food that is coming
      border: AppColors.border,
      elevation: AppElevation.flat,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  part.vendorName(languageCode),
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              AppStatusPill(
                label: trackingStepLabel(l10n, part.currentStep),
                tone: AppStatusTone.danger,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.partMeta(
              itemCountText(l10n, part.itemCount, languageCode),
              money(part.totalPiasters),
            ),
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          if (refusal != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.partRefusedReason(
                refusalReasonLabel(l10n, refusal.reasonCode),
              ),
              style: textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          if (refusal == null)
            Text(
              l10n.partNotComingMoney,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            )
          else if (charged > 0) ...[
            Text(
              l10n.partRefusedCharged(money(charged)),
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              l10n.partNotComingChargeStays,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ] else
            Text(
              l10n.partRefusedNoCharge,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}
