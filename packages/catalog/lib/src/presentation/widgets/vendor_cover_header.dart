import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/cart_repository.dart';
import '../../domain/vendor_branding.dart';
import '../vendor_kind_glyph.dart';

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
    this.typeCode,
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

  /// vendors.type_code: which glyph the placeholder band draws when there is no
  /// cover. Null on a caller that does not know it, and the band then draws the
  /// storefront it drew before (0341).
  final String? typeCode;

  @override
  Widget build(BuildContext context) {
    final cover = brandingPhotoUrl(coverKey);
    // the band says the same thing the logo tile does: a pharmacy's page is
    // not a storefront (0341)
    final placeholder = AppPhotoPlaceholder(
      radius: 0,
      iconSize: AppIconSize.stateScreen,
      icon: vendorKindGlyph(typeCode),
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
