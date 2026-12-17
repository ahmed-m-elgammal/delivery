import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../domain/vendor.dart';
import '../../l10n/catalog_localizations.dart';

/// The card a pin opens: what Google Maps cannot know about a shop.
///
/// Open or closed now, how long the order takes, the delivery fee, any offer
/// running and how far it is from the customer's own point. It reads the vendor
/// it is given and decides nothing: the screen owns which one is open.
class VendorMapCard extends StatelessWidget {
  const VendorMapCard({
    super.key,
    required this.vendor,
    required this.onClose,
    this.onOpen,
  });

  final Vendor vendor;
  final VoidCallback onClose;
  final void Function(String vendorId)? onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final distance = vendor.distanceMeters;
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    vendor.name(language),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded),
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppStatusPill(
                  label: vendor.isClosed
                      ? l10n.vendorMapClosed
                      : l10n.vendorMapOpenNow,
                  tone: vendor.isClosed
                      ? AppStatusTone.neutral
                      : AppStatusTone.success,
                ),
                if ((vendor.promoEn ?? '').isNotEmpty ||
                    (vendor.promoAr ?? '').isNotEmpty)
                  AppStatusPill(
                    label: l10n.vendorMapOffer,
                    tone: AppStatusTone.warning,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              _facts(language, l10n, distance),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            if (onOpen != null) ...[
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: AppButton(
                  // the card's title is the shop's name: repeating it in the
                  // button costs three lines on a long one and adds nothing
                  label: l10n.vendorMapOpenShop,
                  onPressed: () => onOpen!(vendor.id),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// The three facts on one line, separated by a dot so a long Arabic string
  /// wraps the same way the English one does.
  String _facts(String language, CatalogLocalizations l10n, double? distance) {
    final parts = <String>[
      l10n.vendorMapPrepMinutes(
        AppNumberFormat.integer(vendor.etaMinMinutes, language),
      ),
      // the unit travels with the number: "15" alone makes the customer guess
      // pounds, minutes or a percentage
      l10n.vendorMapDeliveryFee(
        AppNumberFormat.egpFromPiasters(vendor.deliveryFeePiasters, language),
        l10n.currencyEgp,
      ),
      if (distance != null)
        l10n.vendorMapDistance(
          AppNumberFormat.digitsOf(
            (distance / 1000).toStringAsFixed(1),
            language,
          ),
        ),
    ];
    return parts.join(' · ');
  }
}
