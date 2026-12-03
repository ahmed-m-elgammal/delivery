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
    this.dimmed = false,
    super.key,
  });

  final VendorStatus status;

  /// Block side; AppSize.vendorLogo on cards.
  final double size;

  /// Fades and greys the picture only, for a closed vendor. Text stays at full
  /// token colours so it keeps its contrast (AA, tokens.json pairs).
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: dimmed ? AppOpacity.dimmed : 1,
              child: AppPhotoPlaceholder(
                iconSize: AppIconSize.vendorLogo,
                muted: dimmed,
              ),
            ),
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
