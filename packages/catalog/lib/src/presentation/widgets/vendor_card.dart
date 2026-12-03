import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/vendor.dart';

/// One vendor on the home list (wireframe 1-home: photo tile, name,
/// type/ETA/fee meta, hours line, status pill).
class VendorCard extends StatelessWidget {
  const VendorCard({required this.vendor, required this.typeLabel, super.key});

  final Vendor vendor;

  /// Vendor type in the active locale, resolved from home categories.
  final String typeLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final (pillLabel, pillTone) = switch (vendor.status) {
      VendorStatus.open => (l10n.statusOpen, AppStatusTone.success),
      VendorStatus.busy => (l10n.statusBusy, AppStatusTone.warning),
      VendorStatus.closed => (l10n.statusClosed, AppStatusTone.neutral),
    };
    return AppCard(
      onTap: () {},
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppSize.vendorTile,
            height: AppSize.vendorTile,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(
              Icons.photo_outlined,
              size: AppIconSize.vendorTile,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        vendor.name(languageCode),
                        style: textTheme.titleSmall
                            ?.copyWith(fontWeight: AppFontWeights.emphasis),
                      ),
                    ),
                    AppStatusPill(label: pillLabel, tone: pillTone),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.vendorMeta(
                    typeLabel,
                    '${vendor.etaMinMinutes}-${vendor.etaMaxMinutes}',
                    '${AppNumberFormat.egpFromPiasters(vendor.deliveryFeePiasters, languageCode)} ${l10n.currencyEgp}',
                  ),
                  style: textTheme.bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  vendor.hoursLine(languageCode),
                  style: textTheme.bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
