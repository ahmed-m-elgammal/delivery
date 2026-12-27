import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_job.dart';
import '../domain/rider_order.dart';
import 'ready_ago.dart';
import 'rider_step_pill.dart';

/// One order on the rider home: every open bag of it on one card.
///
/// One order is one job. The server sends one card per bag (0132, 0133), and
/// the home used to draw one card per bag, so a two-bag order read as two
/// separate jobs to run. The job card names the order once, lists the pickups
/// it still needs with each shop's own step, and prints the lead bag's own
/// figure - never a sum made here, and never the order's aggregate, which no
/// single door pays.
class RiderJobCard extends StatelessWidget {
  const RiderJobCard({
    required this.job,
    required this.now,
    this.onOpenPickup,
    super.key,
  });

  final RiderJob job;
  final DateTime now;

  /// Opens one bag's own screen. Null leaves the pickups as rows with nothing
  /// behind them, and then no chevron is drawn.
  ///
  /// The whole card opens the first pickup as well, because the card this
  /// replaced was tappable whole and a single-bag order would otherwise make
  /// the rider hit one row to open his only bag.
  final void Function(RiderOrder part)? onOpenPickup;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final muted = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final (label, tone) = riderStepPill(l10n, job.statusCode);
    final fee = l10n.riderAmountEgp(
      AppNumberFormat.egpFromPiasters(
        job.parts.first.deliveryFeePiasters,
        locale,
      ),
    );
    final onOpenPickup = this.onOpenPickup;
    // A bag with nothing to prepare has no ready time, and "ready unknown"
    // would read as a fault; the accepted step is the one that explains it.
    final ago = job.statusCode == 'accepted'
        ? null
        : readyAgo(l10n, job.readyAt, now) ?? l10n.riderReadyUnknown;
    return AppCard(
      key: Key('rider_job_card_${job.orderId ?? job.parts.first.partId}'),
      onTap: onOpenPickup == null ? null : () => onOpenPickup(job.parts.first),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.riderOrderNumber(job.parts.first.number),
                  style: text.titleMedium,
                ),
              ),
              AppStatusPill(label: label, tone: tone),
              if (onOpenPickup != null) ...[
                const SizedBox(width: AppSpacing.xs),
                // Direction-aware on its own: chevron_right_rounded carries
                // matchTextDirection in the pinned SDK, so Icon mirrors it in
                // RTL. Do not swap it by hand.
                const Icon(
                  Icons.chevron_right_rounded,
                  size: AppIconSize.headerAction,
                  color: AppColors.textSecondary,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          // Each pickup is its own row, with its own step and its own money:
          // the bags of one order move independently, and the headline pill is
          // only the slowest of them.
          for (final part in job.parts)
            _PickupRow(
              part: part,
              l10n: l10n,
              locale: locale,
              text: text,
              muted: muted,
              scheme: scheme,
              showStep: job.parts.length > 1,
              onTap: onOpenPickup == null ? null : () => onOpenPickup(part),
              chevron: onOpenPickup != null,
            ),
          const Divider(height: AppSize.hairline),
          const SizedBox(height: AppSpacing.sm),
          // One string, so the separator between the count and the time is a
          // translated character and not a literal drawn beside two of them.
          Text(
            ago == null
                ? l10n.riderJobPickups(job.pickupCount)
                : l10n.riderJobPickupsAgo(
                    l10n.riderJobPickups(job.pickupCount),
                    ago,
                  ),
            style: muted,
          ),
          // when a scheduled order is for (0356): the rider knows before he
          // rides out that this bag is for 7pm, not for now
          if (job.scheduledFor != null) ...[
            Text(
              l10n.riderScheduledFor(
                AppDateFormat.time(job.scheduledFor!.toLocal(), locale),
              ),
              key: const Key('rider_job_scheduled_for'),
              style: muted?.copyWith(color: AppColors.primary),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          const SizedBox(height: AppSpacing.sm),
          // The order's fee, once for the card: it is the order's, not a bag's,
          // so it does not belong on a row. Where a row's own figure already
          // carries it, the line names the fee; where no row does, it says where
          // the fee comes from.
          if (job.feeToCollect) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              job.feeInRow
                  ? l10n.riderDeliveryFee(fee)
                  : l10n.riderFeeWithFirst(fee),
              key: const Key('rider_job_fee_with_first'),
              style: text.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One pickup's row on the job card: the shop, its own step, and that bag's own
/// money.
///
/// The money is per bag because the correct total is not one number: with two
/// bags the rider may be carrying both to one door or one now and one later.
/// Each row is a figure the server sent for that bag, so each is true on its
/// own and nothing is added up here.
class _PickupRow extends StatelessWidget {
  const _PickupRow({
    required this.part,
    required this.l10n,
    required this.locale,
    required this.text,
    required this.muted,
    required this.scheme,
    required this.showStep,
    required this.onTap,
    required this.chevron,
  });

  final RiderOrder part;
  final RiderLocalizations l10n;
  final String locale;
  final TextTheme text;
  final TextStyle? muted;
  final ColorScheme scheme;
  final bool showStep;
  final VoidCallback? onTap;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final cash = RiderPartCash.of(part);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppBidiText(
                    part.vendorName(locale),
                    style: text.titleSmall?.copyWith(
                      fontWeight: AppFontWeights.emphasis,
                    ),
                  ),
                  if (part.branchName != null)
                    AppBidiText(part.branchName!, style: muted),
                  const SizedBox(height: AppSpacing.xs),
                  // A Wrap, not a Row: at a large text scale in a narrow
                  // column the amount drops to its own line instead of
                  // overflowing beside the label.
                  Wrap(
                    spacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        cash.source == RiderJobCash.door
                            ? l10n.riderPoolCash
                            : l10n.riderFoodCash,
                        style: text.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        l10n.riderAmountEgp(
                          AppNumberFormat.egpFromPiasters(cash.piasters, locale),
                        ),
                        key: Key('rider_part_cash_${part.partId}'),
                        style: text.titleSmall?.copyWith(
                          fontWeight: AppFontWeights.emphasis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            // A single-bag order already says its step in the headline: a
            // second identical pill beside the shop name is noise.
            if (showStep)
              AppStatusPill(
                label: riderStepPill(l10n, part.status).$1,
                tone: riderStepPill(l10n, part.status).$2,
              ),
            if (chevron) ...[
              const SizedBox(width: AppSpacing.xs),
              Icon(
                Icons.chevron_right_rounded,
                size: AppIconSize.headerAction,
                color: AppColors.textSecondary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
