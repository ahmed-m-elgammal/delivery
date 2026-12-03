import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Soft-crimson photo placeholder tile (MVVM audit A8: one place
/// instead of five hand-built copies) until real imagery lands.
class AppPhotoPlaceholder extends StatelessWidget {
  const AppPhotoPlaceholder({
    this.width,
    this.height,
    this.radius = AppRadius.md,
    this.iconSize = AppIconSize.vendorTile,
    this.muted = false,
    super.key,
  });

  /// Null sizes fill the parent (the vendor cover).
  final double? width;
  final double? height;
  final double radius;
  final double iconSize;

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
        color: muted ? AppColors.background : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Center(
        child: Icon(
          Icons.photo_outlined,
          size: iconSize,
          color: muted ? AppColors.textSecondary : AppColors.primary,
        ),
      ),
    );
  }
}
