import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_statement.dart';

/// One entry on the rider's own account: what it was, which way it moved the
/// balance, and the ledger's amount as a magnitude.
///
/// The tag carries the direction in words with an icon, so no row ever shows a
/// bare minus and the colour is never the only signal (R7). A settlement is two
/// different events with one entry type: negative is money he handed in,
/// positive is money the company paid him (0103). Rows carry no settlement_id
/// and no method, so a row says which way the money went and never how.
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
    // Null icon means the row states no direction: the arrow is the same claim
    // as the word, so a row whose kind the app does not know gets neither.
    final (IconData? tagIcon, tag) = switch (row.kind) {
      // a payout takes money off what the company owes him, not off what he owes
      RiderLedgerKind.paidOut => (
        Icons.trending_down_rounded,
        l10n.riderDoneTagCompanyDown,
      ),
      // an earning is in his favour whether he owes the company or it owes him,
      // so this tag names no debt at all
      RiderLedgerKind.earning => (
        Icons.trending_down_rounded,
        l10n.riderDoneTagEarning,
      ),
      // an unknown entry type has no known direction to state
      RiderLedgerKind.other => (null, l10n.riderDoneTagOther),
      _ => row.amountPiasters > 0
          ? (Icons.trending_up_rounded, l10n.riderDoneTagUp)
          : (Icons.trending_down_rounded, l10n.riderDoneTagDown),
    };
    final when = row.createdAt;
    final code = row.orderCode;
    final sub = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    // Two lines per entry: what it was and what it did to the balance, then
    // one quiet line saying which way and when. The old tile gave the tag its
    // own line and the order code another, so a single entry stood four lines
    // tall on a 320 screen and the date wrapped into the order number.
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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyLarge,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      // The key is how a test finds the figure that belongs to
                      // this row. Reading "the last text in the tile" broke the
                      // day the date line moved under the amount: the test then
                      // compared the day number against the money and called a
                      // correct screen wrong. A row states its amount once, by
                      // key, whatever order the layout puts things in.
                      Text(
                        l10n.riderAmountEgp(
                          AppNumberFormat.egpFromPiasters(
                            row.amountPiasters.abs(),
                            locale,
                          ),
                        ),
                        key: Key('rider_ledger_amount_${row.id}'),
                        style: text.titleMedium?.copyWith(
                          fontWeight: AppFontWeights.emphasis,
                        ),
                      ),
                    ],
                  ),
                  if (tagIcon != null || when != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        if (tagIcon != null) ...[
                          Icon(
                            tagIcon,
                            size: AppIconSize.meta,
                            color: sub?.color,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                        ],
                        Expanded(
                          child: Text(
                            tag,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: sub,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (code != null || when != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      [
                        if (code != null) l10n.riderOrderNumber(code),
                        if (when != null)
                          l10n.riderDoneWhen(
                            AppDateFormat.dayMonth(when, locale),
                            // The time keeps its own marker: Arabic writes
                            // «٧:٤٠ م», and a plain space let the «م» fall to
                            // the next line alone, where it reads as a stray
                            // letter rather than the time's suffix. A
                            // non-breaking space binds the two, so the break
                            // happens at the date or at the order code.
                            AppDateFormat.time(
                              when,
                              locale,
                            ).replaceAll(' ', '\u00A0'),
                          ),
                      ].join('  '),
                      // Two lines, not one: Arabic needs about a third more
                      // width for the same words, and on a 320 screen at text
                      // scale 1.3 one line dropped the time off the end. The
                      // order code stays (it is how a rider names an order when
                      // something goes wrong), so the line wraps instead.
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: sub,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
