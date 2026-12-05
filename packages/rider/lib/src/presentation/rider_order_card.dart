import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_order.dart';
import 'ready_ago.dart';

/// One row of the rider home: order code, vendor, current step, time since
/// ready and the cash to collect. The number is the one he asks for at the
/// door, so it carries the delivery fee while that fee is still uncollected;
/// the fee's own line lives on the order screen, not here.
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
    final ago =
        readyAgo(l10n, locale, order.readyAt, now) ?? l10n.riderReadyUnknown;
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
                // chevron_right does not mirror on its own, and in an Arabic
                // list it would point back at the text it came from.
                Icon(
                  Directionality.of(context) == TextDirection.rtl
                      ? Icons.chevron_left_rounded
                      : Icons.chevron_right_rounded,
                  size: AppIconSize.headerAction,
                  color: AppColors.textSecondary,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(order.vendorName(locale), style: text.bodyLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            ago,
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            l10n.riderCashToCollect,
            style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          Text(
            l10n.riderAmountEgp(
              AppNumberFormat.egpFromPiasters(
                order.cashToCollectPiasters,
                locale,
              ),
            ),
            key: const Key('rider_card_cash'),
            style: text.titleLarge,
          ),
        ],
      ),
    );
  }
}
