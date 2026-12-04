import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/vendor.dart';
import 'vendor_logo_block.dart';
import 'vendor_pill.dart';
import 'vendor_status_pill.dart';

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
    final fleetLabel = vendorFleetLabel(l10n, vendor.fleet);
    final promo = vendor.promo(languageCode);
    final metaStyle = textTheme.bodySmall?.copyWith(
      color: AppColors.textSecondary,
    );
    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          VendorLogoBlock(status: vendor.status, dimmed: vendor.isClosed),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vendor.name(languageCode),
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(vendor.categories(languageCode), style: metaStyle),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.vendorCardEta(
                    AppNumberFormat.digitsOf(vendor.etaText, languageCode),
                  ),
                  style: metaStyle,
                ),
                // a closed vendor says when it opens (tasks 5.5)
                if (vendor.isClosed)
                  Text(
                    vendor.opensAt == null
                        ? vendor.hoursLine(languageCode)
                        : l10n.vendorCardOpensAt(
                            AppDateFormat.time(vendor.opensAt!, languageCode),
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
