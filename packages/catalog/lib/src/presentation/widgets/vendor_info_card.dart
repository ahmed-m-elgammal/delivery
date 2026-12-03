import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/vendor.dart';
import '../../domain/vendor_page_data.dart';

/// Vendor info card overlapping the cover photo (wireframe 2-vendor,
/// info block per Ali 52401086's reference): name, Open/Closed pill +
/// type chip, category line, prep time and fee, who delivers, address
/// and phone. No exact hours and no rating (ratings are not built).
class VendorInfoCard extends StatelessWidget {
  const VendorInfoCard({required this.data, super.key});

  final VendorPageData data;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final vendor = data.vendor;
    // Ali 52401086: status shows Open or Closed only; a busy vendor
    // is still open.
    final (pillLabel, pillTone) = switch (vendor.status) {
      VendorStatus.open ||
      VendorStatus.busy =>
        (l10n.statusOpen, AppStatusTone.success),
      VendorStatus.closed => (l10n.statusClosed, AppStatusTone.neutral),
    };
    final fleetLabel = switch (vendor.fleet) {
      DeliveryFleet.vendor => l10n.vendorFleetVendor,
      DeliveryFleet.marketak => l10n.vendorFleetMarketak,
    };
    final metaStyle =
        textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            vendor.name(languageCode),
            style: textTheme.titleLarge
                ?.copyWith(fontWeight: AppFontWeights.emphasis),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              AppStatusPill(label: pillLabel, tone: pillTone),
              const SizedBox(width: AppSpacing.sm),
              AppStatusPill(
                label: vendor.type(languageCode),
                tone: AppStatusTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            vendor.categories(languageCode),
            style: textTheme.bodyMedium
                ?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.vendorPageMeta(
              '${vendor.etaMinMinutes}-${vendor.etaMaxMinutes}',
              AppNumberFormat.egpFromPiasters(
                vendor.deliveryFeePiasters,
                languageCode,
              ),
              l10n.currencyEgp,
            ),
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(fleetLabel, style: metaStyle),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.vendorAddressLine(data.address(languageCode), data.phone),
            style: metaStyle,
          ),
        ],
      ),
    );
  }
}
