import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/vendor.dart';

/// One vendor on the home list: tinted icon tile (placeholder until
/// vendor photos exist), name, rating, ETA and delivery fee.
class VendorCard extends StatelessWidget {
  const VendorCard({required this.vendor, super.key});

  final Vendor vendor;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    return AppCard(
      onTap: () {},
      child: Row(
        children: [
          Container(
            width: AppSize.vendorTile,
            height: AppSize.vendorTile,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(
              Icons.storefront_outlined,
              size: AppIconSize.vendorTile,
              color: AppColors.primary,
            ),
          ),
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
                Row(
                  children: [
                    const Icon(Icons.star_outline,
                        size: AppIconSize.meta, color: AppColors.warning),
                    Text(
                      vendor.rating.toStringAsFixed(1),
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    const Icon(Icons.schedule,
                        size: AppIconSize.meta, color: AppColors.textSecondary),
                    Text(
                      l10n.etaMin(vendor.etaMinutes),
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Text(
                      l10n.deliveryFeeLabel,
                      style: textTheme.bodySmall
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    vendor.deliveryFee == 0
                        ? Text(
                            l10n.freeDelivery,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.success,
                              fontWeight: AppFontWeights.emphasis,
                            ),
                          )
                        : PriceLabel(
                            amount: vendor.feeAmount,
                            currency: l10n.currencyEgp,
                          ),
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
