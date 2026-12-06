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
    super.key,
  });

  /// Positive: he owes the company. Negative: the company owes him.
  final int balancePiasters;

  final String locale;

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
    final scheme = Theme.of(context).colorScheme;
    final balance = balancePiasters;
    final (icon, sign) = balance > 0
        ? (Icons.trending_up_rounded, l10n.riderDoneSignOwe)
        : balance < 0
        ? (Icons.trending_down_rounded, l10n.riderDoneSignOwed)
        : (Icons.check_circle_rounded, l10n.riderDoneSignZero);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance_rounded,
                size: AppIconSize.headerAction,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  l10n.riderDoneNetLabel,
                  style: text.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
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
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(icon, size: AppIconSize.headerAction),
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
          if (balance == 0)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                l10n.riderDoneSignZeroSub,
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.riderDoneNetCaption,
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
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
                              balance < 0
                                  ? l10n.riderDoneNetSupport
                                  : l10n.riderDoneNetSupportOwe,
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
