import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_pool.dart';
import 'ready_ago.dart';

/// One order waiting in the pool, as a rider sees it before taking it. A
/// two-vendor cart is one card naming both vendors: whoever takes it takes both
/// bags and the one delivery fee. No customer field exists on the model; the
/// customer details arrive on the cards the claim returns.
///
/// The card reads top to bottom in the order a rider decides: which order, from
/// where, how long it has waited, what he collects, then the one button. The
/// vendor is the headline, the money is the second thing, and the distance is a
/// quiet mark on the first line rather than a fourth voice beside the name.
class RiderPoolCard extends StatelessWidget {
  const RiderPoolCard({
    required this.order,
    required this.now,
    required this.onClaim,
    this.claiming = false,
    this.blocked = false,
    super.key,
  });

  final RiderPoolOrder order;
  final DateTime now;
  final VoidCallback onClaim;
  final bool claiming;

  /// The rider is at the cap: the button is off and the card says why.
  final bool blocked;

  /// Past a kilometre, kilometres with one decimal.
  String _distance(RiderLocalizations l10n, int metres) => metres >= 1000
      ? l10n.riderPoolDistanceKm((metres / 1000).toStringAsFixed(1))
      : l10n.riderPoolDistance(metres);

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final muted = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    // A bag with nothing to prepare has no ready time by design, so "ready time
    // unknown" read as a fault on the screen where a rider decides whether to
    // take it (0131). The payload says which case this is.
    final ago = order.needsPreparation
        ? readyAgo(l10n, order.readyAt, now) ?? l10n.riderReadyUnknown
        : l10n.riderPoolNoPrep;
    final distance = order.distanceM;
    return AppCard(
      key: Key('rider_pool_card_${order.orderId}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.riderOrderNumber(order.number),
                  style: text.labelLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (distance != null)
                AppStatusPill(
                  label: _distance(l10n, distance),
                  tone: AppStatusTone.neutral,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          // The vendor is the headline: it is what the rider recognises on the
          // street, and the thing he chooses between two open orders by.
          for (final v in order.vendors) ...[
            AppBidiText(
              v.name(locale),
              style: text.titleMedium?.copyWith(
                fontWeight: AppFontWeights.emphasis,
              ),
            ),
            if (v.branchName != null) AppBidiText(v.branchName!, style: muted),
            if (v.branchAddress != null)
              AppBidiText(v.branchAddress!, style: muted),
          ],
          const SizedBox(height: AppSpacing.sm),
          // One meta line instead of two stacked ones: what is in the bag and
          // how long it has waited, read as one fact about the order.
          Row(
            children: [
              Text(l10n.riderPoolItems(order.itemCount), style: muted),
              _Dot(color: scheme.onSurfaceVariant),
              Expanded(child: Text(ago, style: muted)),
            ],
          ),
          // when a scheduled order is for (0356, the job card's line, reused):
          // this part only reaches the pool an hour before its slot (0355), so
          // the rider is choosing between now and 19:00 right here
          if (order.scheduledFor != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.riderScheduledFor(
                AppDateFormat.time(order.scheduledFor!.toLocal(), locale),
              ),
              key: Key('rider_pool_scheduled_for_${order.orderId}'),
              style: muted?.copyWith(color: AppColors.primary),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          const Divider(height: AppSize.hairline),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.riderPoolCash,
            style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          Text(
            l10n.riderAmountEgp(
              AppNumberFormat.egpFromPiasters(order.cashPiasters, locale),
            ),
            key: Key('rider_pool_cash_${order.orderId}'),
            style: text.titleLarge?.copyWith(
              fontWeight: AppFontWeights.emphasis,
            ),
          ),
          // The fee is a note on the figure, not a second figure: one quiet
          // line under the amount, where it cannot be read as another thing to
          // collect.
          if (!order.deliveryFeeCollected)
            Text(
              l10n.riderPoolFeeIncluded(
                l10n.riderAmountEgp(
                  AppNumberFormat.egpFromPiasters(
                    order.deliveryFeePiasters,
                    locale,
                  ),
                ),
              ),
              style: muted,
            ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            key: Key('rider_pool_claim_${order.orderId}'),
            label: claiming ? l10n.riderPoolClaiming : l10n.riderPoolClaim,
            kind: AppButtonKind.primary,
            onPressed: blocked || claiming ? null : onClaim,
          ),
          if (blocked) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.riderPoolAtCap,
              key: const Key('rider_pool_at_cap'),
              style: muted,
            ),
          ],
        ],
      ),
    );
  }
}

/// A three-pixel separator between two facts on one line. Not a text dot: a
/// literal would be a hardcoded glyph, and it must not be read out.
class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      // An icon at a spacing token, not a sized box: no magic number and it
      // scales with the theme like everything else.
      child: Icon(Icons.circle, size: AppSpacing.xs, color: color),
    ),
  );
}
