import 'package:core/core.dart';

import '../../l10n/rider_localizations.dart';

/// The amount a weighed line is for, as the rider reads it: whole kilos as
/// kilos ("1 kg"), everything else in grams ("500 g"). The digits stay Western
/// in both languages (the app's rule) and go through the shared formatter, so
/// the label is never a number built by hand.
///
/// The same rule the cart's cartWeightLabel uses for the customer's line. The
/// words come from this module's own ARB, because a module never borrows
/// another module's screen text.
String riderWeightLabel(RiderLocalizations l10n, int grams) {
  final wholeKilos = grams >= 1000 && grams % 1000 == 0;
  final value = AppNumberFormat.integer(wholeKilos ? grams ~/ 1000 : grams, 'en');
  return wholeKilos
      ? l10n.riderItemWeightKilograms(value)
      : l10n.riderItemWeightGrams(value);
}
