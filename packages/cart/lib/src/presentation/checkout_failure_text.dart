/// The checkout's refusal codes, said in the customer's language. One place for
/// the mapping (the same shape the address screen uses for add_address), so a
/// new backend code is added once and an unknown code falls back to the generic
/// line, never to server prose.
library;

import '../../l10n/cart_localizations.dart';

/// The line checkout shows when placement was refused.
///
/// [code] is the backend's own (`place_order:<code>`), or null when the failure
/// never reached the server. [needsAddress] keeps the missing-address case on
/// its own line, because the screen offers the address screen next to it.
String checkoutFailureText(
  CartLocalizations l10n, {
  required String? code,
  required bool needsAddress,
}) {
  if (needsAddress) return l10n.addressNeedOne;
  return switch (code) {
    'place_order:vendor_busy' => l10n.orderErrorVendorBusy,
    _ => l10n.orderPlaceFailed,
  };
}
