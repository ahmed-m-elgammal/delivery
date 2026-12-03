import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/vendor.dart';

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
          _LogoBlock(pillLabel: pillLabel, pillTone: pillTone),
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
                      _VendorPill(
                        label: promo,
                        icon: Icons.local_offer_outlined,
                        filled: true,
                      ),
                    _VendorPill(
                      label: l10n.vendorCardFee(
                        AppNumberFormat.egpFromPiasters(
                          vendor.deliveryFeePiasters,
                          languageCode,
                        ),
                        l10n.currencyEgp,
                      ),
                    ),
                    _VendorPill(label: fleetLabel),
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

/// Rounded logo block with the Open/Closed badge over its bottom edge,
/// like the reference card's status pill.
class _LogoBlock extends StatelessWidget {
  const _LogoBlock({required this.pillLabel, required this.pillTone});

  final String pillLabel;
  final AppStatusTone pillTone;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppSize.vendorLogo,
      height: AppSize.vendorLogo,
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: const Icon(
                Icons.photo_outlined,
                size: AppIconSize.vendorLogo,
                color: AppColors.primary,
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: AppStatusPill(label: pillLabel, tone: pillTone),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small card pill: filled crimson with an icon for promos, soft
/// crimson tint for the delivery fee and who-delivers labels.
class _VendorPill extends StatelessWidget {
  const _VendorPill({required this.label, this.icon, this.filled = false});

  final String label;
  final IconData? icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final foreground = filled ? AppColors.onPrimary : AppColors.onPrimarySoft;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: filled ? AppColors.primary : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: AppIconSize.meta, color: foreground),
            const SizedBox(width: AppSpacing.xs),
          ],
          Flexible(
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .labelSmall
                  ?.copyWith(color: foreground),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
