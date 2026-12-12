import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/cart_localizations.dart';
import 'cart_line_tile.dart';

/// The cart's items, one block per vendor, and the way back to the menu
/// (wireframe 3-checkout). Kept out of the screen so the screen stays about
/// what it shows and where it goes.
class CheckoutLines extends StatelessWidget {
  const CheckoutLines({
    required this.parts,
    required this.onQuantity,
    required this.onAddMore,
    super.key,
  });

  /// Live vendor parts: one per vendor (schema-v1).
  final List<CartVendorPart> parts;

  /// A quantity stepper moved; 0 removes the line.
  /// A quantity stepper moved; 0 removes the line. The second argument is the
  /// line's own key, not the product id: two selections of one item are two
  /// lines (flow 1.4).
  final void Function(String vendorId, String lineKey, int quantity)
  onQuantity;

  /// "Add more items": back to where the customer came from.
  final VoidCallback onAddMore;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final part in parts) ...[
          Text(
            part.vendor.name(lang),
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: AppFontWeights.emphasis),
          ),
          for (final line in part.lines)
            CartLineTile(
              line: line,
              onChanged: (quantity) =>
                  onQuantity(part.vendor.id, line.key, quantity),
            ),
        ],
        TextButton(onPressed: onAddMore, child: Text(l10n.addMoreItems)),
      ],
    );
  }
}
