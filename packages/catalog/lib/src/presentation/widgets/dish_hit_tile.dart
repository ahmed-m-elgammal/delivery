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
          _PhotoSlot(url: menuPhotoUrl(hit.imageKey)),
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
                PriceLabel(
                  amount: AppNumberFormat.egpFromPiasters(
                    hit.pricePiasters,
                    languageCode,
                  ),
                  currency: l10n.currencyEgp,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap != null) return card;
    return Opacity(opacity: AppOpacity.dimmed, child: card);
  }
}

/// The dish's photo slot: the vendor's picture when there is one the app can
/// load, the shared placeholder otherwise. It is the same 84 px block the menu
/// row draws, so a search result and the row it opens look like one list.
class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    return SizedBox(
      width: AppSize.menuPhoto,
      height: AppSize.menuPhoto,
      child: url == null || url.isEmpty
          ? const AppPhotoPlaceholder()
          : AppImage.network(
              url,
              fit: BoxFit.cover,
              fallback: const AppPhotoPlaceholder(),
            ),
    );
  }
}
