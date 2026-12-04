import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// Plain-language fee breakdown (tasks 5.9): items, delivery, total,
/// all formatted from integer piasters via AppNumberFormat.
class CartFeeCard extends StatelessWidget {
  const CartFeeCard({
    required this.itemsSubtotalPiasters,
    required this.deliveryPiasters,
    required this.totalPiasters,
    this.discountPiasters = 0,
    this.showDelivery = true,
    super.key,
  });

  final int itemsSubtotalPiasters;
  final int deliveryPiasters;
  final int totalPiasters;

  /// Applied promo discount in integer piasters; a discount row
  /// appears between delivery and total when above zero (tasks 5.9's
  /// plain breakdown). Renders as a positive amount: the label
  /// carries the discount meaning, and a leading hyphen is a bidi
  /// neutral that RTL paragraphs push after the digits (B17).
  final int discountPiasters;

  /// False on a pickup order, which has no delivery fee to show (0045); the
  /// items, discount and total rows stay.
  final bool showDelivery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final lang = Localizations.localeOf(context).languageCode;
    final l10n = CartLocalizations.of(context);

    Widget row(String label, int piasters, {bool bold = false}) {
      final style = bold
          ? theme.titleMedium
          : theme.bodyMedium?.copyWith(color: AppColors.textSecondary);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: style),
            Text(
              l10n.moneyAmount(
                AppNumberFormat.egpFromPiasters(piasters, lang),
                l10n.currencyEgp,
              ),
              style: style,
            ),
          ],
        ),
      );
    }

    return AppCard(
      child: Column(
        children: [
          row(l10n.itemsLabel, itemsSubtotalPiasters),
          if (showDelivery) row(l10n.deliveryLabel, deliveryPiasters),
          // positive amount: the label carries the meaning; a leading
          // hyphen is a bidi neutral that RTL pushes after the
          // digits (B17)
          if (discountPiasters > 0) row(l10n.discountLabel, discountPiasters),
          const Divider(height: AppSpacing.lg),
          row(l10n.totalLabel, totalPiasters, bold: true),
        ],
      ),
    );
  }
}
