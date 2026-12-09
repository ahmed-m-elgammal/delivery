import '../../l10n/cart_localizations.dart';
import 'reorder_use_case.dart';

/// What Order again tells the customer, in one place so the shell and the test
/// cannot disagree about which reason it names.
///
/// Two things can keep a line out, and they are different problems: the item is
/// gone from the menu or sold out ([ReorderResult.skipped]), or its vendor is
/// past what the cart may hold ([ReorderResult.skippedVendors]). When the cap is
/// the only reason nothing went in, the customer must not hear that the items
/// are unavailable: that blames the menu for a limit of the cart.
///
/// Returns null when everything went in and there is nothing to say. When
/// nothing went in and no line was skipped for either reason - a past order with
/// no reorderable lines - the generic line is the honest one.
String? reorderMessage(
  ReorderResult result,
  int vendorLimit,
  CartLocalizations l10n,
) {
  final reasons = <String>[
    if (result.skipped > 0) l10n.reorderSkipped(result.skipped),
    if (result.skippedVendors > 0)
      l10n.reorderSkippedVendors(result.skippedVendors, vendorLimit),
  ];
  if (reasons.isNotEmpty) return reasons.join('\n');
  return result.isEmpty ? l10n.reorderNothing : null;
}
