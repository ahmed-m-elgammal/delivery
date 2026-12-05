import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_pressable.dart';

/// Circular icon button with a real 48px hit area; the visible circle
/// stays smaller where the design wants it (MVVM audit A3). Used for
/// cover overlay buttons, the menu add button and the cart button.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    required this.icon,
    this.onTap,
    this.diameter = AppSize.overlayButton,
    this.iconSize = AppIconSize.overlayIcon,
    this.background,
    this.foreground = AppColors.primary,
    this.haptic,
    super.key,
  });

  final IconData icon;
  final VoidCallback? onTap;

  /// Visible circle diameter; the hit area stays AppSize.tapTarget.
  final double diameter;
  final double iconSize;

  /// Circle color behind the icon; null draws no circle (bare icon,
  /// like the home header cart).
  final Color? background;
  final Color foreground;

  /// Haptic played when the finger lifts on the button; null stays quiet.
  final AppHaptic? haptic;

  @override
  Widget build(BuildContext context) {
    return AppPressable(
      enabled: onTap != null,
      haptic: haptic,
      child: SizedBox(
        width: AppSize.tapTarget,
        height: AppSize.tapTarget,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Center(
            child: Container(
              width: diameter,
              height: diameter,
              decoration: BoxDecoration(
                color: background,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: iconSize, color: foreground),
            ),
          ),
        ),
      ),
    );
  }
}
