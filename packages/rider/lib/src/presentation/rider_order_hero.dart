import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_order.dart';

/// The top of the order screen: the number the shop reads off the phone, the
/// restaurant it comes from, and how far apart the two stops are.
///
/// The number is the one thing a rider says out loud at a counter, so it is the
/// screen's largest line, with the restaurant under it (Ali's review, 9 Dec:
/// the cash was the hero while the number was the thinnest text on the screen).
/// The branch is not repeated up here: it names itself in the pickup block,
/// where the rider walks into it. The distance rides at the end of the row,
/// where a rider reads it before he sets off.
class RiderOrderHero extends StatelessWidget {
  const RiderOrderHero({required this.order, super.key});

  final RiderOrder order;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final text = Theme.of(context).textTheme;
    final distance = order.stopsDistanceM;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // A fixed-direction token, not free text: the number keeps its
              // own left-to-right order on an Arabic screen.
              Text(
                order.number,
                textDirection: TextDirection.ltr,
                style: text.headlineSmall?.copyWith(
                  fontWeight: AppFontWeights.emphasis,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              // Both names bring their own direction: `30 Cafe` otherwise
              // reads as `Cafe 30` on an Arabic screen.
              AppBidiText(order.vendorName(locale), style: text.titleMedium),
            ],
          ),
        ),
        if (distance != null) ...[
          const SizedBox(width: AppSpacing.sm),
          StopDistanceChip(metres: distance),
        ],
      ],
    );
  }
}

/// How far apart the two stops are, as a chip beside the order number.
///
/// It is the straight-line distance between the branch pin and the customer's
/// pin: the card carries both (0154) and the app has no routing service, so
/// this is the one figure it can stand behind. It is never drawn as a drive
/// time or a remaining distance, because neither is known here. With no pin on
/// either stop the hero draws no chip at all rather than a guess.
class StopDistanceChip extends StatelessWidget {
  const StopDistanceChip({required this.metres, super.key});

  final int metres;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    // Under a kilometre the metre figure is the useful one; past it, one
    // decimal of a kilometre, the same reading the pool card gives.
    final label = metres >= 1000
        ? l10n.riderStopsDistanceKm((metres / 1000).toStringAsFixed(1))
        : l10n.riderStopsDistanceM(metres);
    return Semantics(
      label: l10n.riderStopsDistanceLabel,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.straighten_rounded,
              size: AppIconSize.meta,
              color: AppColors.onPrimarySoft,
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              label,
              style: text.labelLarge?.copyWith(color: AppColors.onPrimarySoft),
            ),
          ],
        ),
      ),
    );
  }
}
