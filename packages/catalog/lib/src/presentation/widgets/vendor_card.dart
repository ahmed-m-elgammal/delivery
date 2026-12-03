import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/vendor.dart';
import 'vendor_logo_block.dart';
import 'vendor_pill.dart';

/// One vendor on the home list, styled after Ali 52402895's reference:
/// a logo block with an Open/Closed badge, then name, category line,
/// prep time, and pills for the promo (when the vendor has one), the
/// delivery fee and who delivers. No rating (ratings are not built)
/// and no exact hours.
class VendorCard extends StatelessWidget {
  const VendorCard({required this.vendor, this.onTap, super.key});

  final Vendor vendor;

  /// Card tap; the home body pushes the vendor page.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    // Ali 52401086/52402895: Open or Closed only; busy is still open.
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
    final promo = vendor.promo(languageCode);
    final metaStyle =
        textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          VendorLogoBlock(pillLabel: pillLabel, pillTone: pillTone),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vendor.name(languageCode),
                  style: textTheme.titleSmall
                      ?.copyWith(fontWeight: AppFontWeights.emphasis),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(vendor.categories(languageCode), style: metaStyle),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.vendorCardEta(
                    '${vendor.etaMinMinutes}-${vendor.etaMaxMinutes}',
                  ),
                  style: metaStyle,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    if (promo != null)
                      VendorPill(
                        label: promo,
                        icon: Icons.local_offer_outlined,
                        filled: true,
                      ),
                    VendorPill(
                      label: l10n.vendorCardFee(
                        AppNumberFormat.egpFromPiasters(
                          vendor.deliveryFeePiasters,
                          languageCode,
                        ),
                        l10n.currencyEgp,
                      ),
                    ),
                    VendorPill(label: fleetLabel),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
