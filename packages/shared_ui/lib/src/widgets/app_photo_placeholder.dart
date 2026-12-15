import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Warm-neutral placeholder tile for a picture that has not arrived yet
/// (MVVM audit A8: one place instead of five hand-built copies).
///
/// The glyph is a shop, not a picture frame: a broken-image icon reads as
/// something that failed to load, and these tiles are the first thing a
/// customer sees on the home screen and the menu. Every tile that has no
/// photo - vendor logo, vendor cover, menu row, cart row - draws this same
/// shop on the same neutral tint, so an empty photo slot looks designed
/// rather than missing. It carried the brand tint until the neutral-surface
/// pass: a page of pink tiles read as a pink app.
class AppPhotoPlaceholder extends StatelessWidget {
  const AppPhotoPlaceholder({
    this.width,
    this.height,
    this.radius = AppRadius.md,
    this.iconSize = AppIconSize.vendorTile,
    this.icon = Icons.storefront_rounded,
    this.muted = false,
    super.key,
  });

  /// Null sizes fill the parent (the vendor cover).
  final double? width;
  final double? height;
  final double radius;
  final double iconSize;

  /// The glyph; a vendor's own type glyph where the tile knows its type,
  /// the shopfront everywhere else.
  final IconData icon;

  /// Neutral grey-warm tile instead of soft crimson, for something
  /// that is not available (a closed vendor). Fill and icon only, no
  /// text, so no contrast pair changes.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: muted ? AppColors.background : AppColors.neutralTint,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Center(
        child: Icon(
          icon,
          size: iconSize,
          color: muted ? AppColors.textSecondary : AppColors.primary,
        ),
      ),
    );
  }
}
