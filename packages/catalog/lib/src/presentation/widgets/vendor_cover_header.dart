import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../domain/cart_repository.dart';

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
    super.key,
  });

  /// Cart listenable; only the badge rebuilds on add-to-cart.
  final ValueListenable<CartSnapshot> cart;

  final double scale;

  /// Cart entry action; the shell routes guests to sign-in first.
  final VoidCallback? onViewCart;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSize.vendorCover,
      child: ClipRect(
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.topCenter,
          child: Stack(
            children: [
              const Positioned.fill(
                child: AppPhotoPlaceholder(
                  radius: 0,
                  iconSize: AppIconSize.stateScreen,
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
                        onTap: () => Navigator.of(context).maybePop(),
                        background: AppColors.surface,
                      ),
                      const Spacer(),
                      ValueListenableBuilder<CartSnapshot>(
                        valueListenable: cart,
                        builder: (context, snapshot, _) => AppCartButton(
                          count: snapshot.itemCount,
                          onTap: onViewCart ?? () {},
                          background: AppColors.surface,
                        ),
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
