import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/cart_repository.dart';
import '../../domain/vendor_branding.dart';

/// Full-bleed cover with circular white overlay buttons: back on the
/// start side, the cart with its badge on the end side.
///
/// [scale] lets the page zoom the cover as the customer scrolls up; the
/// zoom is clipped to the cover's own box so it never paints over the info
/// card that overlaps it.
class VendorCoverHeader extends StatelessWidget {
  const VendorCoverHeader({
    required this.cart,
    this.scale = 1,
    this.onViewCart,
    this.coverKey,
    super.key,
  });

  /// Cart listenable; only the badge rebuilds on add-to-cart.
  final ValueListenable<CartSnapshot> cart;

  final double scale;

  /// Cart entry action; the shell routes guests to sign-in first.
  final VoidCallback? onViewCart;

  /// vendors.cover_key: the wide picture the vendor uploaded. Null (or a build
  /// with no photo service) draws the placeholder band this header always had.
  final String? coverKey;

  @override
  Widget build(BuildContext context) {
    final cover = brandingPhotoUrl(coverKey);
    const placeholder = AppPhotoPlaceholder(
      radius: 0,
      iconSize: AppIconSize.stateScreen,
    );
    return SizedBox(
      height: AppSize.vendorCover,
      child: ClipRect(
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.topCenter,
          child: Stack(
            children: [
              Positioned.fill(
                child: cover == null
                    ? placeholder
                    : AppImage.network(
                        cover,
                        fit: BoxFit.cover,
                        radius: 0,
                        fallback: placeholder,
                      ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      AppIconButton(
                        icon: Icons.arrow_back_rounded,
                        label: CatalogLocalizations.of(context).backAction,
                        onTap: () => Navigator.of(context).maybePop(),
                        background: AppColors.surface,
                      ),
                      const Spacer(),
                      AppCartButton.listening(
                        source: cart,
                        countOf: (snapshot) => snapshot.itemCount,
                        onTap: onViewCart,
                        tooltip: CatalogLocalizations.of(context).viewCart,
                        background: AppColors.surface,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
