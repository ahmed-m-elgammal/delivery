import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../domain/vendor.dart';
import 'vendor_status_pill.dart';

/// Rounded vendor logo block with the Open/Closed badge over its
/// bottom edge (Ali 52402895's home cards and the 52413705 vendor
/// info card share it).
class VendorLogoBlock extends StatelessWidget {
  const VendorLogoBlock({
    required this.status,
    this.size = AppSize.vendorLogo,
    super.key,
  });

  final VendorStatus status;

  /// Block side; AppSize.vendorLogo on cards.
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          const Positioned.fill(
            child: AppPhotoPlaceholder(iconSize: AppIconSize.vendorLogo),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: VendorStatusPill(status: status),
            ),
          ),
        ],
      ),
    );
  }
}
