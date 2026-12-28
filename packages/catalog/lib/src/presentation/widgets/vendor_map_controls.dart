import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// The map's own overlay controls: frame every pinned shop, and jump back to
/// the customer's point when one is known.
class VendorMapControls extends StatelessWidget {
  const VendorMapControls({
    required this.fitAllLabel,
    required this.myLocationLabel,
    this.onFitAll,
    this.onMyLocation,
    super.key,
  });

  final String fitAllLabel;
  final String myLocationLabel;
  final VoidCallback? onFitAll;
  final VoidCallback? onMyLocation;

  @override
  Widget build(BuildContext context) {
    final fitAll = onFitAll;
    final myLocation = onMyLocation;
    if (fitAll == null && myLocation == null) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (fitAll != null)
          AppIconButton(
            icon: Icons.zoom_out_map_rounded,
            label: fitAllLabel,
            onTap: fitAll,
            background: AppColors.surface,
            foreground: AppColors.primary,
          ),
        if (fitAll != null && myLocation != null)
          const SizedBox(height: AppSpacing.xs),
        if (myLocation != null)
          AppIconButton(
            icon: Icons.my_location_rounded,
            label: myLocationLabel,
            onTap: myLocation,
            background: AppColors.surface,
            foreground: AppColors.primary,
          ),
      ],
    );
  }
}
