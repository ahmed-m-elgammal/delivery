import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/vendor.dart';
import 'vendor_logo_block.dart';

/// One vendor on the home list, in the layout Ali approved on the home
/// mockups (Telegram 84213502): a type placeholder with the Open or Closed
/// badge on its corner for a fresh read, the name, one line of up to three tags,
/// one meta line of ETA and fee, "Own riders" only for a vendor that delivers
/// itself, and the opening time for a closed vendor. No rating (ratings are not
/// built) and no promo pill: the approved card carries neither.
class VendorCard extends StatelessWidget {
  const VendorCard({
    required this.vendor,
    this.onTap,
    this.onCall,
    this.showLiveStatus = true,
    super.key,
  });

  final Vendor vendor;

  /// Dials the shop. Offered only where a card would otherwise have nothing to
  /// do about a read that failed - the offline home (idea 11) - so a customer
  /// with no signal can still call the shop they can see.
  final ValueChanged<String>? onCall;

  /// Card tap; the home body pushes the vendor page.
  final VoidCallback? onTap;

  /// True only for a fresh read; cached status must not be shown as live.
  final bool showLiveStatus;

  /// The glyph for a vendor with no logo yet, by vendor type. Logos stay
  /// placeholders until vendor upload exists (Ali 84213502).
  static IconData _logoIcon(String? typeCode) => switch (typeCode) {
    'restaurant' => Icons.restaurant_rounded,
    _ => Icons.storefront_rounded,
  };

  /// The card's one meta line: prep time, delivery fee, and - when the app
  /// knows where the customer is - how far the shop is. The distance is the
  /// same `distance_m` the map's cards show, so a customer who has an address
  /// can tell 0.8 km from 2.4 km without opening the map; a card with no point
  /// behind it leaves the number out instead of inventing one.
  String _metaLine(CatalogLocalizations l10n, String languageCode) {
    final eta = AppNumberFormat.digitsOf(vendor.etaText, languageCode);
    final fee = AppNumberFormat.egpFromPiasters(
      vendor.deliveryFeePiasters,
      languageCode,
    );
    final distance = vendor.distanceMeters;
    if (distance == null) return l10n.vendorCardMeta(eta, fee, l10n.currencyEgp);
    // under a kilometre the kilometre formatter prints "0.0", which reads as a
    // value that failed rather than as a shop across the street
    if (distance < 1000) {
      return l10n.vendorCardMetaDistanceM(
        eta,
        fee,
        l10n.currencyEgp,
        AppNumberFormat.metres(distance, languageCode),
      );
    }
    return l10n.vendorCardMetaDistance(
      eta,
      fee,
      l10n.currencyEgp,
      AppNumberFormat.kilometres(distance, languageCode),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final closed = showLiveStatus && vendor.isClosed;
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
            showStatusBadge: showLiveStatus,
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
                // three segments - ETA, fee, distance - and the distance is the
                // one that used to vanish at 320 dp or a large text scale,
                // silently, with today's line coming back. No line cap: at 320
                // dp and 1.5x text the line wraps to a second and a third line
                // rather than dropping its last segment, so the card grows and
                // the number stays.
                Text(
                  _metaLine(l10n, languageCode),
                  style: metaStyle,
                ),
                if (vendor.hasOwnRiders)
                  Text(l10n.vendorCardOwnRiders, style: metaStyle),
                if (onCall != null && vendor.branchPhones.isNotEmpty)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppButton(
                      kind: AppButtonKind.text,
                      label: l10n.vendorCardCall,
                      onPressed: () => onCall!(vendor.branchPhones.first),
                    ),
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
