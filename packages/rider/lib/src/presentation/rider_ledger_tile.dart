import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_statement.dart';

/// One line on the rider's own account.
///
/// An order's line carries the three figures that answer a rider's question in
/// one look: what he collected on that order, what he earned on it, and what it
/// leaves him owing the company. All three are the server's (0147), which sums
/// the order's own ledger rows itself. The screen never adds, subtracts or
/// groups an amount: the order's cash is written per part while its earning is
/// written once, the rows carry no part_id, and one page of rows is not the
/// whole ledger, so a figure derived here could disagree with the balance above
/// it. That figure is about his money and must not be able to move.
///
/// A row that belongs to no order - a hand-in, a credit, a payout, anything the
/// ledger grows later - fills only the last column. It has an amount and no
/// collection and no earning, and printing a zero in either would be a claim
/// the ledger never made.
class RiderLedgerTile extends StatelessWidget {
  const RiderLedgerTile({required this.row, required this.locale, super.key});

  final RiderLedgerRow row;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final (icon, label) = switch (row.kind) {
      RiderLedgerKind.cashCollected => (
        Icons.payments_rounded,
        l10n.riderDoneRowCollected,
      ),
      RiderLedgerKind.handedIn => (
        Icons.check_circle_outline_rounded,
        l10n.riderDoneRowSettlement,
      ),
      RiderLedgerKind.paidOut => (
        Icons.account_balance_wallet_rounded,
        l10n.riderDoneRowPayout,
      ),
      RiderLedgerKind.earning => (
        Icons.receipt_long_rounded,
        l10n.riderDoneRowEarning,
      ),
      RiderLedgerKind.other => (
        Icons.swap_horiz_rounded,
        l10n.riderDoneRowOther,
      ),
    };
    final when = row.createdAt;
    final code = row.orderCode;
    final collected = row.collectedPiasters;
    final earned = row.earnedPiasters;
    final net = row.netPiasters;
    final sub = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    // The identifier line: which order, and when. A rider has to be able to
    // name the order when something goes wrong, so the code stays. It is the
    // bare code and not "Order MK-4471": on a 320 screen at 1.3 that word costs
    // the width the time needs. A row with no order is named by its label.
    final identifier = [
      if (code != null) code else label,
      if (when != null)
        l10n.riderDoneWhen(
          AppDateFormat.dayMonth(when, locale),
          // The time keeps its own marker: Arabic writes «٧:٤٠ م», and a plain
          // space let the «م» fall to the next line alone, where it reads as a
          // stray letter rather than the time's suffix. A non-breaking space
          // binds the two, so the break happens at the date or the order code.
          AppDateFormat.time(
            when,
            locale,
          ).replaceAll(' ', '\u00A0'),
        ),
    ].join('  ');
    // The money is printed without the unit: the header above the list already
    // says EGP, and three "EGP"s on one line is the width a 320 screen does not
    // have. The figures are magnitudes; what they mean is the column's word.
    String money(int piasters) =>
        AppNumberFormat.egpFromPiasters(piasters.abs(), locale);
    Widget cell(String? heading, String? value, {Key? key, bool strong = false}) {
      final style = strong
          ? text.titleMedium?.copyWith(fontWeight: AppFontWeights.emphasis)
          : text.titleMedium;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The heading is always drawn, even where the figure is missing: the
          // three columns have to sit on one line across the list, and a row
          // whose label is absent would put its own number on the heading line
          // instead of under it. A space keeps the height without a word.
          Text(heading ?? ' ', maxLines: 1, style: sub),
          const SizedBox(height: AppSpacing.xs),
          if (value == null)
            const SizedBox.shrink()
          else
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(value, key: key, style: style),
            ),
        ],
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSize.primaryAction),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: AppIconSize.meta, color: scheme.onSurfaceVariant),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    identifier,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: sub,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: cell(
                          collected == null ? null : l10n.riderDoneColCollected,
                          collected == null ? null : money(collected),
                          key: Key('rider_ledger_collected_${row.id}'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: cell(
                          earned == null ? null : l10n.riderDoneColEarned,
                          earned == null ? null : money(earned),
                          key: Key('rider_ledger_earned_${row.id}'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: cell(
                          net == null ? null : l10n.riderDoneColOwes,
                          // A row that is not an order shows its own amount in
                          // this column: it has no collection and no earning,
                          // and its amount is what it does to the balance.
                          money(net ?? row.amountPiasters),
                          key: Key('rider_ledger_amount_${row.id}'),
                          strong: true,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
