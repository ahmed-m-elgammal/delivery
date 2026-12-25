import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../domain/vendor.dart';
import '../../domain/vendor_branding.dart';
import 'vendor_status_pill.dart';

/// Rounded vendor logo block with the Open/Closed badge over its
/// bottom edge (Ali 52402895's home cards and the 52413705 vendor
/// info card share it).
class VendorLogoBlock extends StatelessWidget {
  const VendorLogoBlock({
    required this.status,
    this.size = AppSize.vendorLogo,
    this.iconSize = AppIconSize.vendorLogo,
    this.dimmed = false,
    this.cornerBadge = false,
    this.icon = Icons.storefront_rounded,
    this.logoKey,
    this.showStatus = true,
    super.key,
  });

  final VendorStatus status;

  /// Block side; AppSize.vendorLogo on the info card.
  final double size;

  /// Side of the glyph inside the block.
  final double iconSize;

  /// The glyph for a vendor with no logo yet, by vendor type.
  final IconData icon;

  /// vendors.logo_key: the picture the vendor uploaded from its dashboard.
  /// Null (or a build with no photo service) keeps the type glyph, which is
  /// what every vendor showed before uploads existed.
  final String? logoKey;

  /// Draws the badge on the block's top corner instead of its bottom edge,
  /// which is where a home card carries it (Ali 84213502's mockups). The
  /// info card keeps the bottom edge it always had.
  final bool cornerBadge;

  /// Fades and greys the picture only, for a closed vendor. Text stays at full
  /// token colours so it keeps its contrast (AA, tokens.json pairs).
  final bool dimmed;

  /// Draws the Open or Closed pill over the block. False where the block is too
  /// small to carry one and the words beside it already say the same thing,
  /// which is the deals rail's 40 dp tile.
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final address = brandingPhotoUrl(logoKey);
    final placeholder = AppPhotoPlaceholder(
      iconSize: iconSize,
      icon: icon,
      muted: dimmed,
    );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: dimmed ? AppOpacity.dimmed : 1,
              // the vendor's own logo when it has one, the type glyph otherwise;
              // a picture the gateway no longer has reads as the same tile an
              // empty slot draws, not as a fault
              child: address == null
                  ? placeholder
                  : AppImage.network(
                      address,
                      fit: BoxFit.cover,
                      radius: AppRadius.md,
                      fallback: placeholder,
                    ),
            ),
          ),
          if (showStatus)
            Align(
              alignment: cornerBadge
                  ? AlignmentDirectional.topStart
                  : Alignment.bottomCenter,
              // On the corner the badge has only the block's width to live in,
              // so it takes the whole of it and scales down rather than
              // wrapping "Closed" onto two lines.
              child: cornerBadge
                  ? FittedBox(
                      fit: BoxFit.scaleDown,
                      child: VendorStatusPill(status: status),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      child: VendorStatusPill(status: status),
                    ),
            ),
        ],
      ),
    );
  }
}
