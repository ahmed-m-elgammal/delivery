import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/cart_repository.dart';

/// Home header (wireframe 1-home): deliver-to address block, cart icon
/// with the item-count badge on the trailing side. The Speed M brand
/// mark leads the header per Ali 52327382.
///
/// The address block is the home's address selector (Ali 84150019 point 1:
/// "Deliver to…" comes first because the delivery fee and the vendor list
/// depend on it), so it is always on screen and opens the saved addresses.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    required this.address,
    required this.cartItemCount,
    this.cart,
    this.onCartTap,
    this.onAddressTap,
    this.showMap = false,
    this.onToggleMap,
    super.key,
  });

  final String address;

  /// The count the home data arrived with, used until the cart says
  /// otherwise.
  final int cartItemCount;

  /// The live cart. When given, the badge follows the cart itself, so an
  /// add or a removal shows at once and a cart being re-read keeps its
  /// number instead of waiting for the page to reload (Wave 2: the badge
  /// never flashes zero while the cart refreshes).
  final ValueListenable<CartSnapshot>? cart;

  /// Cart entry action; the shell routes guests to sign-in first
  /// (Ali 52467270).
  final VoidCallback? onCartTap;

  /// The address block was tapped: the shell opens the saved addresses and
  /// saves the pick as the default. Null on a build with no address book,
  /// and the block is then a plain label rather than a dead control.
  final VoidCallback? onAddressTap;

  /// Whether the map is the view on screen, so the toggle shows the way back.
  final bool showMap;

  /// The list/map toggle (Ali, 17 Dec): the same vendors, two ways of looking
  /// at them. Null on a build with no map, and the header keeps its two
  /// controls.
  final VoidCallback? onToggleMap;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final live = cart;
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Image.asset(
            'assets/brand/marketak_icon.png',
            package: 'shared_ui',
            width: AppSize.headerLogo,
            height: AppSize.headerLogo,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: _addressBlock(l10n, textTheme)),
        if (onToggleMap != null)
          IconButton(
            onPressed: onToggleMap,
            tooltip: showMap ? l10n.vendorMapHide : l10n.vendorMapShow,
            icon: Icon(
              showMap ? Icons.view_list_rounded : Icons.map_outlined,
              color: AppColors.textPrimary,
            ),
          ),
        if (live == null)
          _cartButton(cartItemCount)
        else
          ValueListenableBuilder<CartSnapshot>(
            valueListenable: live,
            builder: (context, snapshot, _) => _cartButton(snapshot.itemCount),
          ),
      ],
    );
  }

  /// The deliver-to block. A customer with no saved address yet sees the
  /// prompt that opens the picker instead of an empty corner: the address is
  /// the one thing the rest of the screen is priced against.
  Widget _addressBlock(CatalogLocalizations l10n, TextTheme textTheme) {
    final line = address.isEmpty ? l10n.chooseAddress : address;
    final block = ConstrainedBox(
      // the cart icon beside it is a 48 px target; the block matches it so the
      // whole line is tappable without moving the header
      constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.deliverTo,
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_on_rounded,
                size: AppIconSize.meta,
                color: AppColors.primary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  line,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: AppIconSize.meta,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ],
      ),
    );
    final tap = onAddressTap;
    if (tap == null) return block;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: block,
      ),
    );
  }

  Widget _cartButton(int count) => AppCartButton(
    count: count,
    onTap: onCartTap ?? () {},
    foreground: AppColors.textPrimary,
    iconSize: AppIconSize.headerAction,
  );
}
