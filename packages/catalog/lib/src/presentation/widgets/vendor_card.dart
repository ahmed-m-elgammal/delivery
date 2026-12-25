import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/vendor.dart';
import '../../domain/vendor_branding.dart';
import '../vendor_glyph.dart';
import 'vendor_status_pill.dart';

/// One vendor on the home list: the shop's own cover photo, then its name, one
/// line of up to three tags, one meta line of ETA and fee, "Own riders" only
/// for a vendor that delivers itself, and the opening time for a closed vendor.
///
/// Ali, 26 Dec 2026: the list has to read as food rather than as a list of
/// names, so the picture leads and the type glyph is only what a shop with no
/// picture shows. The photo is vendors.cover_key, the same one the vendor page
/// header draws and the vendor uploads from its own dashboard (0189), so no new
/// read and no new storage: the card reads what the page already read.
///
/// No rating and no promo pill: ratings are not built, and a per-shop offer is
/// drawn by the deals rail, not repeated on every card (Ali, 26 Dec 2026).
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
    final closed = vendor.isClosed;
    final tags = vendor.tags(languageCode);
    final metaStyle = textTheme.bodySmall?.copyWith(
      color: AppColors.textSecondary,
    );
    return AppCard(
      onTap: onTap,
      // the photo is the card's top edge, so the card owns the padding and the
      // picture bleeds into its own corners
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cover(context),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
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

  /// The shop's own picture with the Open or Closed pill on it. A closed shop
  /// fades the picture only; its words keep the token colours they need to stay
  /// readable (the AA pairs in tokens.json).
  Widget _cover(BuildContext context) {
    final address = brandingPhotoUrl(vendor.coverKey);
    final placeholder = AppPhotoPlaceholder(
      radius: AppRadius.none,
      icon: vendorGlyph(vendor.typeCode),
      muted: vendor.isClosed,
    );
    return SizedBox(
      height: AppSize.vendorCardPhoto,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Opacity(
            opacity: vendor.isClosed ? AppOpacity.dimmed : 1,
            child: address == null
                ? placeholder
                : AppImage.network(
                    address,
                    fit: BoxFit.cover,
                    radius: AppRadius.none,
                    fallback: placeholder,
                  ),
          ),
          PositionedDirectional(
            start: AppSpacing.sm,
            top: AppSpacing.sm,
            child: VendorStatusPill(status: vendor.status),
          ),
        ],
      ),
    );
  }
}
