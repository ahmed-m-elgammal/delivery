import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/vendor.dart';
import 'vendor_logo_block.dart';

/// One vendor on the home list, in the layout Ali approved on the home
/// mockups (Telegram 84213502): a type placeholder with the Open or Closed
/// badge on its corner, the name, one line of up to three tags, one meta
/// line of ETA and fee, "Own riders" only for a vendor that delivers itself,
/// and the opening time for a closed vendor. No rating (ratings are not
/// built) and no promo pill: the approved card carries neither.
class VendorCard extends StatelessWidget {
  const VendorCard({required this.vendor, this.onTap, this.now, super.key});

  final Vendor vendor;

  /// The clock the "min left" line counts from; tests pin it. A card that
  /// closes soon is the only one that reads it, and an ordinary card never
  /// rebuilds on a timer.
  final DateTime? now;

  /// Card tap; the home body pushes the vendor page.
  final VoidCallback? onTap;

  /// The glyph for a vendor with no logo yet, by vendor type. Logos stay
  /// placeholders until vendor upload exists (Ali 84213502).
  static IconData _logoIcon(String? typeCode) => switch (typeCode) {
    'restaurant' => Icons.restaurant_rounded,
    _ => Icons.storefront_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final closed = vendor.isClosed;
    // how long is left, only when the server said the shutters are close
    final closingIn = !closed && vendor.closesSoon
        ? vendor.minutesUntilClose(now ?? DateTime.now())
        : null;
    final tags = vendor.tags(languageCode);
    final metaStyle = textTheme.bodySmall?.copyWith(
      color: AppColors.textSecondary,
    );
    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          VendorLogoBlock(
            status: vendor.status,
            size: AppSize.vendorTile,
            iconSize: AppIconSize.vendorTile,
            icon: _logoIcon(vendor.typeCode),
            logoKey: vendor.logoKey,
            dimmed: closed,
            cornerBadge: true,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vendor.name(languageCode),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                    // a closed vendor greys out whole, name included
                    color: closed ? AppColors.textSecondary : null,
                  ),
                ),
                if (tags.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    tags,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: metaStyle,
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.vendorCardMeta(
                    AppNumberFormat.digitsOf(vendor.etaText, languageCode),
                    AppNumberFormat.egpFromPiasters(
                      vendor.deliveryFeePiasters,
                      languageCode,
                    ),
                    l10n.currencyEgp,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: metaStyle,
                ),
                if (vendor.hasOwnRiders)
                  Text(l10n.vendorCardOwnRiders, style: metaStyle),
                // an open shop about to shut says how long is left: the same
                // line a closed one uses to say when it opens, so the customer
                // who reads the card at 10:45 knows what he is walking into
                if (closingIn != null)
                  Text(
                    l10n.vendorCardClosingSoon(
                      AppNumberFormat.integer(closingIn, languageCode),
                    ),
                    style: metaStyle?.copyWith(color: AppColors.primary),
                  ),
                // a closed vendor says when it opens (tasks 5.5)
                if (closed)
                  Text(
                    vendor.opensAt == null
                        ? vendor.hoursLine(languageCode)
                        : l10n.vendorCardOpensAt(
                            AppDateFormat.time(vendor.opensAt!, languageCode),
                          ),
                    style: metaStyle,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
