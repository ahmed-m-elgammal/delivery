import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_order.dart';
import 'ready_ago.dart';

/// One row of the rider home: order code, vendor, current step, time since
/// ready and the cash to collect. The number is the one he asks for at the
/// door. Nothing sends it yet (`cash_to_collect_piasters` has no producer), so
/// the card shows the food cash and says where the fee goes; when a migration
/// starts sending the figure the card shows that instead. Nothing here adds the
/// fee to anything.
class RiderOrderCard extends StatelessWidget {
  const RiderOrderCard({
    required this.order,
    required this.now,
    this.onTap,
    super.key,
  });

  final RiderOrder order;
  final DateTime now;

  /// Opens the order. Null leaves the card a card; a card that navigates
  /// carries a chevron, so it does not look like a box that happens to be
  /// tappable.
  final VoidCallback? onTap;

  (String, AppStatusTone) _step(RiderLocalizations l10n) =>
      switch (order.status) {
        'accepted' => (l10n.riderStatusAccepted, AppStatusTone.warning),
        'ready' => (l10n.riderStatusReady, AppStatusTone.warning),
        'picked_up' => (l10n.riderStatusPickedUp, AppStatusTone.inProgress),
        'on_the_way' => (l10n.riderStatusOnTheWay, AppStatusTone.inProgress),
        _ => (l10n.riderStatusOther, AppStatusTone.neutral),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final (label, tone) = _step(l10n);
    // A part with nothing to prepare has no ready time, and "ready unknown"
    // would read as a fault: the pill already says he can collect it.
    final ago = order.status == 'accepted'
        ? null
        : readyAgo(l10n, order.readyAt, now) ?? l10n.riderReadyUnknown;
    final onTap = this.onTap;
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.riderOrderNumber(order.number),
                  style: text.titleMedium,
                ),
              ),
              AppStatusPill(label: label, tone: tone),
              if (onTap != null) ...[
                const SizedBox(width: AppSpacing.xs),
                // Direction-aware on its own: chevron_right_rounded carries
                // matchTextDirection in the pinned Flutter SDK, so Icon
                // mirrors it in RTL. Do not swap it by hand: the swap this
                // replaces flipped the glyph and Icon flipped it back, which
                // left the Arabic chevron pointing into the text.
                const Icon(
                  Icons.chevron_right_rounded,
                  size: AppIconSize.headerAction,
                  color: AppColors.textSecondary,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          AppBidiText(order.vendorName(locale), style: text.bodyLarge),
          const SizedBox(height: AppSpacing.xs),
          if (ago != null)
            Text(
              ago,
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          const SizedBox(height: AppSpacing.md),
          // No server sends the total yet, so the headline is the food cash,
          // which is exact, and the line under it names the fee and the part
          // that carries it. When a migration starts sending the figure, the
          // headline becomes the total and this line goes away.
          Text(
            order.cashToCollectPiasters == null
                ? l10n.riderFoodCash
                : l10n.riderCashToCollect,
            style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          Text(
            l10n.riderAmountEgp(
              AppNumberFormat.egpFromPiasters(
                order.cashToCollectPiasters ?? order.cashPiasters,
                locale,
              ),
            ),
            key: const Key('rider_card_cash'),
            style: text.titleLarge,
          ),
          if (order.cashToCollectPiasters == null)
            Text(
              l10n.riderFeeWithFirst(
                l10n.riderAmountEgp(
                  AppNumberFormat.egpFromPiasters(
                    order.deliveryFeePiasters,
                    locale,
                  ),
                ),
              ),
              key: const Key('rider_card_fee_with_first'),
              style: text.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}
