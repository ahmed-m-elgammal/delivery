import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_order.dart';
import 'ready_ago.dart';

/// One row of the rider home: order code, vendor, current step, time since
/// ready and the cash for this bag. The delivery fee is not shown here.
class RiderOrderCard extends StatelessWidget {
  const RiderOrderCard({required this.order, required this.now, super.key});

  final RiderOrder order;
  final DateTime now;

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
    return AppCard(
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
            l10n.riderCashForBag,
            style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          Text(
            l10n.riderAmountEgp(
              AppNumberFormat.egpFromPiasters(order.cashPiasters, locale),
            ),
            style: text.titleLarge,
          ),
        ],
      ),
    );
  }
}
