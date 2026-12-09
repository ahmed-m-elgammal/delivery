import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// The lines around the place-order button: the free-cancel window above it,
/// then the cash-only note and the way to reach a person below.
///
/// Kept together so the three notes read as one block and the screen does not
/// grow a fourth copy of the same centered small print.
class CheckoutFootnotes extends StatelessWidget {
  const CheckoutFootnotes({required this.actions, super.key});

  /// The place-order button and its error line.
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final body = Theme.of(context).textTheme.bodySmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.freeCancelNote,
          textAlign: TextAlign.center,
          style: body?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        actions,
        const SizedBox(height: AppSpacing.md),
        Text(
          l10n.cashOnlyNote,
          textAlign: TextAlign.center,
          style: body?.copyWith(color: AppColors.textSecondary),
        ),
        Text(
          l10n.needHelpWhatsApp,
          textAlign: TextAlign.center,
          style: body?.copyWith(fontWeight: AppFontWeights.emphasis),
        ),
      ],
    );
  }
}
