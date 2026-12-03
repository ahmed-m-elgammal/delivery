import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// Rounded vendor logo block with the Open/Closed badge over its
/// bottom edge (Ali 52402895's home cards and the 52413705 vendor
/// info card share it).
class VendorLogoBlock extends StatelessWidget {
  const VendorLogoBlock({
    required this.pillLabel,
    required this.pillTone,
    this.size = AppSize.vendorLogo,
    super.key,
  });

  final String pillLabel;
  final AppStatusTone pillTone;

  /// Block side; AppSize.vendorLogo on cards.
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: const Icon(
                Icons.photo_outlined,
                size: AppIconSize.vendorLogo,
                color: AppColors.primary,
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: AppStatusPill(label: pillLabel, tone: pillTone),
            ),
          ),
        ],
      ),
    );
  }
}
