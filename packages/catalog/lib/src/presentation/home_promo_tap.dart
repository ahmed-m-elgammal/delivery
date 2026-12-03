import 'package:flutter/widgets.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import '../domain/promo.dart';

/// Tap handler for a home promo (tasks 5.3), or null when the card is not
/// tappable: no action, or a code promo with nowhere to send the code.
VoidCallback? promoTapFor(
  BuildContext context,
  Promo promo, {
  required ValueChanged<String>? onApplyCode,
  required ValueChanged<String> onOpenVendor,
}) {
  switch (promo.action) {
    case OpenVendorAction(:final vendorId):
      return () => onOpenVendor(vendorId);
    case ApplyCodeAction(:final code):
      if (onApplyCode == null) return null;
      return () {
        onApplyCode(code);
        AppSnackBar.show(
          context,
          CatalogLocalizations.of(context).promoCodeSaved(code),
        );
      };
    case null:
      return null;
  }
}
