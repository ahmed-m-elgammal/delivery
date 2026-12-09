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
/// it still needs with each shop's own step, and prints the order's cash as the
/// server worked it out (0161) - never a sum made here, which could disagree
/// with the ledger.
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
    final cash = job.cashPiasters;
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
          // Each pickup is its own row with its own step: the bags of one order
          // move independently, and the headline pill is only the slowest of
          // them.
          for (final part in job.parts)
            InkWell(
              onTap: onOpenPickup == null ? null : () => onOpenPickup(part),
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
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    // A single-bag order already says its step in the headline:
                    // a second identical pill beside the shop name is noise.
                    if (job.parts.length > 1)
                      AppStatusPill(
                        label: riderStepPill(l10n, part.status).$1,
                        tone: riderStepPill(l10n, part.status).$2,
                      ),
                    if (onOpenPickup != null) ...[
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
          // No order figure and more than one bag to run: the app will not add
          // one up, so it draws no money at all rather than a number the ledger
          // might disagree with.
          if (cash != null) ...[
            const SizedBox(height: AppSpacing.sm),
            // The label follows the figure, and never claims more than the
            // ledger pays at this door: only a bag's own door figure says "You
            // collect"; the order's cash says it is the order's.
            Text(
              switch (job.cashSource) {
                RiderJobCash.door => l10n.riderPoolCash,
                RiderJobCash.order => l10n.riderJobOrderCash,
                RiderJobCash.food => l10n.riderFoodCash,
                RiderJobCash.none => '',
              },
              style: text.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            Text(
              l10n.riderAmountEgp(
                AppNumberFormat.egpFromPiasters(cash, locale),
              ),
              key: Key('rider_job_cash_${job.orderId ?? job.parts.first.partId}'),
              style: text.titleLarge?.copyWith(
                fontWeight: AppFontWeights.emphasis,
              ),
            ),
          ],
          // The fee line stands on its own: it is where the fee goes, not a
          // claim about what this door pays, so the rider reads it even when the
          // server sent no figure he could collect.
          if (job.feeToCollect) ...[
            const SizedBox(height: AppSpacing.xs),
            // When this door's own figure carries the fee, "collected with the
            // first part delivered" reads like it happens later, and this card
            // has only one bag: the fee line then just says where the fee goes.
            Text(
              job.cashSource == RiderJobCash.door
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
