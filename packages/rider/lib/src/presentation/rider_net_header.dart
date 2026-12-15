import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';

/// The one figure on the Done tab: what is between the rider and the company,
/// read from the statement's `balance` and never derived here.
///
/// The sentence under the number carries the sign in words with an icon beside
/// it (rule R7: colour never alone), the figure is always printed as a
/// magnitude, and the caption says the number is a net, not what is in his
/// hand. Zero is a real answer, printed as a zero and a tick.
class RiderNetHeader extends StatelessWidget {
  const RiderNetHeader({
    required this.balancePiasters,
    required this.locale,
    this.onCallSupport,
    this.todayEarnedPiasters = 0,
    this.periodEarnedPiasters = 0,
    this.periodStart,
    this.todayComplete = true,
    super.key,
  });

  /// Positive: he owes the company. Negative: the company owes him.
  final int balancePiasters;

  final String locale;

  /// What he made today, from the ledger's own per-order figures.
  final int todayEarnedPiasters;

  /// What he made over the entries loaded, whose first day is [periodStart].
  final int periodEarnedPiasters;

  /// The first day the period figure covers, printed beside it: a window with
  /// no edges on screen is a number a rider cannot check. Null on a statement
  /// with no entries, which draws no earnings row at all.
  final DateTime? periodStart;

  /// False when the ledger did not page back past midnight, so the today figure
  /// is a floor and says so instead of passing for the whole day.
  final bool todayComplete;

  /// Dial support; null when no number is configured or no dialler is wired,
  /// which hides the line rather than offering a tap that does nothing. The
  /// line appears in both directions and says which way the money has to go:
  /// a rider who is owed asks how he gets paid, a rider holding company money
  /// asks how he hands it in.
  final VoidCallback? onCallSupport;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final balance = balancePiasters;
    final (icon, sign) = balance > 0
        ? (Icons.trending_up_rounded, l10n.riderDoneSignOwe)
        : balance < 0
        ? (Icons.trending_down_rounded, l10n.riderDoneSignOwed)
        : (Icons.check_circle_rounded, l10n.riderDoneSignZero);
    // Tight on purpose: the figure, the sign in words and the support line, and
    // nothing else. Every point of air here is a ledger row that does not fit
    // above the fold at 1.3 text scale.
    return AppCard(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The amount shrinks instead of clipping at 1.3 text scale and six
          // digits; the currency sits beside it, small, as the spec draws it.
          Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    AppNumberFormat.egpFromPiasters(balance.abs(), locale),
                    key: const Key('rider_done_balance'),
                    style: text.headlineLarge?.copyWith(
                      fontWeight: AppFontWeights.emphasis,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(l10n.riderDoneCurrency, style: text.titleMedium),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Icon(icon, size: AppIconSize.meta),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  sign,
                  style: text.bodyLarge?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
              ),
            ],
          ),
          // What he made, beside what he owes: the question this tab is opened
          // with, answered from the same ledger the rows below come from. Two
          // cells, today first, each a label over its figure (R3).
          if (periodStart != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _EarnedCell(
                      label: todayComplete
                          ? l10n.riderMoneyToday
                          : l10n.riderMoneyTodaySoFar,
                      amount: l10n.riderAmountEgp(
                        AppNumberFormat.egpFromPiasters(
                          todayEarnedPiasters,
                          locale,
                        ),
                      ),
                      valueKey: const Key('rider_money_today'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: _EarnedCell(
                      label: l10n.riderMoneySince(
                        AppDateFormat.dayMonth(periodStart!, locale),
                      ),
                      amount: l10n.riderAmountEgp(
                        AppNumberFormat.egpFromPiasters(
                          periodEarnedPiasters,
                          locale,
                        ),
                      ),
                      valueKey: const Key('rider_money_period'),
                    ),
                  ),
                ],
              ),
            ),
          // Spec 2, "No button on the header": this line is body text (R6:
          // body 18, targets 56px) with a phone icon, no fill, no border and no
          // accent colour, because crimson on this screen means the one action
          // or an error and this is neither. It still reads as tappable through
          // the icon and the words, and it is announced as a button.
          if (balance != 0 && onCallSupport != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Semantics(
                button: true,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    onTap: onCallSupport,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: AppSize.primaryAction,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.call_rounded,
                            size: AppIconSize.headerAction,
                            color: AppColors.textPrimary,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              l10n.riderDoneNetSupport,
                              style: text.bodyLarge?.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One of the two earnings figures: its label above it, the amount in the
/// weight a figure carries (R3), and the currency already in the string the
/// amount was formatted with.
class _EarnedCell extends StatelessWidget {
  const _EarnedCell({
    required this.label,
    required this.amount,
    required this.valueKey,
  });

  final String label;
  final String amount;
  final Key valueKey;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: text.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            amount,
            key: valueKey,
            style: text.titleMedium?.copyWith(
              fontWeight: AppFontWeights.emphasis,
            ),
          ),
        ),
      ],
    );
  }
}
