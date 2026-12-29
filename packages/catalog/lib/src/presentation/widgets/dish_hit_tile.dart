import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/dish_hit.dart';
import '../../domain/menu_photo.dart';

/// One search result: the dish photo, the dish and its price.
///
/// The vendor's name and its Open or Closed state belong to the vendor, so they
/// sit once on the vendor's header above the group (search_vendor_header.dart).
/// Stamped on every card they were the loudest thing in the list and said
/// nothing the row under them did not already say.
class DishHitTile extends StatelessWidget {
  const DishHitTile({required this.hit, this.onTap, super.key});

  final DishHit hit;

  /// Opens the vendor's menu. Null at a closed vendor: the dish is shown, and
  /// a shop that is not taking orders cannot be ordered from.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final card = AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          // a closed vendor dims the picture only. Dimming the whole card took
          // the dish name and its price with it, and half-opacity grey on white
          // is under the contrast minimum for text - the one thing on the row a
          // customer reads (vendor_logo_block draws the same line)
          _PhotoSlot(
            url: menuPhotoUrl(hit.imageKey),
            dimmed: onTap == null,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hit.name(languageCode),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    PriceLabel(
                      amount: AppNumberFormat.egpFromPiasters(
                        hit.pricePiasters,
                        languageCode,
                      ),
                      currency: l10n.currencyEgp,
                    ),
                    // a weighed dish's number is the price of a kilo: printed
                    // bare it reads as the price of a bag of rice
                    if (hit.soldByWeight) ...[
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        l10n.itemPerKilo,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return card;
  }
}

/// The dish's photo slot: the vendor's picture when there is one the app can
/// load, the shared placeholder otherwise. It is the same 84 px block the menu
/// row draws, so a search result and the row it opens look like one list.
class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({this.url, this.dimmed = false});

  final String? url;

  /// Fades and greys the picture only, for a shop that is closed: the name and
  /// the price beside it stay at full token colours so they keep their
  /// contrast.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    final placeholder = AppPhotoPlaceholder(muted: dimmed);
    return SizedBox(
      width: AppSize.menuPhoto,
      height: AppSize.menuPhoto,
      child: Opacity(
        opacity: dimmed ? AppOpacity.dimmed : 1,
        child: url == null || url.isEmpty
            ? placeholder
            : AppImage.network(
                url,
                fit: BoxFit.cover,
                fallback: placeholder,
              ),
      ),
    );
  }
}
