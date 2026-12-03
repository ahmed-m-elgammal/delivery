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
    super.key,
  });

  /// Null sizes fill the parent (the vendor cover).
  final double? width;
  final double? height;
  final double radius;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Center(
        child: Icon(
          Icons.photo_outlined,
          size: iconSize,
          color: AppColors.primary,
        ),
      ),
    );
  }
}
