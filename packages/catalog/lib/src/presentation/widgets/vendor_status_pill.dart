import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/vendor.dart';

/// The one status-pill mapping for vendor cards and the vendor info
/// card (MVVM audit A6). Ali 52401086: Open or Closed only; a busy
/// vendor is still open.
class VendorStatusPill extends StatelessWidget {
  const VendorStatusPill({required this.status, super.key});

  final VendorStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final (label, tone) = switch (status) {
      VendorStatus.open ||
      VendorStatus.busy => (l10n.statusOpen, AppStatusTone.success),
      VendorStatus.closed => (l10n.statusClosed, AppStatusTone.neutral),
    };
    return AppStatusPill(label: label, tone: tone);
  }
}

/// The one who-delivers label (MVVM audit A6).
String vendorFleetLabel(CatalogLocalizations l10n, DeliveryFleet fleet) {
  return switch (fleet) {
    DeliveryFleet.vendor => l10n.vendorFleetVendor,
    DeliveryFleet.marketak => l10n.vendorFleetMarketak,
  };
}
