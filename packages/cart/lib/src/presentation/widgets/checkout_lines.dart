import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/cart_localizations.dart';
import 'cart_line_tile.dart';

/// The order's lines, grouped by shop, with the stepper that changes them.
///
/// This is the summary sheet's content moved into the checkout's first step: a
/// customer buying from two shops sees two blocks, each under its own name,
/// because one order with a part per shop is still one bag per shop to them.
/// Grouping is display only - the order, its fee and the split are the server's.
///
/// The row itself is [CartLineTile], which already draws the photo, the name,
/// the options, the unit price, the stepper and the line total.
class CheckoutLines extends StatelessWidget {
  const CheckoutLines({
    required this.parts,
    required this.onQuantity,
    super.key,
  });

  /// The cart's parts in cart order; a shop's lines stay together because the
  /// cart is built part by part.
  final List<CartVendorPart> parts;

  /// Reports a stepper change as (vendor, line, quantity). Zero removes.
  final void Function(String vendorId, String lineKey, int quantity) onQuantity;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final part in parts) ...[
          Padding(
            padding: const EdgeInsetsDirectional.only(
              top: AppSpacing.sm,
              bottom: AppSpacing.xs,
            ),
            child: Text(
              part.vendor.name(lang),
              style: theme.titleSmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          for (final line in part.lines)
            CartLineTile(
              line: line,
              onChanged: (quantity) =>
                  onQuantity(part.vendor.id, line.key, quantity),
            ),
        ],
        // the sheet said it too: an empty list is the empty cart behind this
        // step, and saying nothing is better than an empty box
        if (parts.isEmpty)
          Text(
            l10n.emptyCartMessage,
            style: theme.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
      ],
    );
  }
}
