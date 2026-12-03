import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/vendor.dart';
import '../../domain/vendor_page_data.dart';
import 'vendor_logo_block.dart';
import 'vendor_pill.dart';

/// Vendor info card overlapping the cover (Ali 52413705's reference):
/// logo block with the Open/Closed badge beside name, categories and
/// the who-delivers pill, then delivery-fee and delivery-time tiles
/// (the rating tile is skipped, ratings are not built), then the
/// address and phone line from wireframe 2-vendor.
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
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vendor.name(languageCode),
                      style: textTheme.titleLarge
                          ?.copyWith(fontWeight: AppFontWeights.emphasis),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      vendor.categories(languageCode),
                      style: textTheme.bodySmall
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    VendorPill(label: fleetLabel),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              VendorLogoBlock(pillLabel: pillLabel, pillTone: pillTone),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  value: l10n.vendorFeeValue(
                    AppNumberFormat.egpFromPiasters(
                      vendor.deliveryFeePiasters,
                      languageCode,
                    ),
                    l10n.currencyEgp,
                  ),
                  caption: l10n.vendorFeeCaption,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _StatTile(
                  value: l10n.vendorCardEta(
                    '${vendor.etaMinMinutes}-${vendor.etaMaxMinutes}',
                  ),
                  caption: l10n.vendorTimeCaption,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.vendorAddressLine(data.address(languageCode), data.phone),
            style: textTheme.bodySmall
                ?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// One stat on the info card (delivery fee, delivery time): bold value
/// over a small caption on a soft crimson tile.
class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.caption});

  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: textTheme.titleSmall
                ?.copyWith(fontWeight: AppFontWeights.emphasis),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            caption,
            style: textTheme.bodySmall
                ?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
