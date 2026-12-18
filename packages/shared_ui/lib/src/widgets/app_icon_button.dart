import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_pressable.dart';

/// Circular icon button with a real 48px hit area; the visible circle
/// stays smaller where the design wants it (MVVM audit A3). Used for
/// cover overlay buttons, the menu add button and the cart button.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    required this.icon,
    this.label,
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

  /// Names the control for a screen reader and on a long press; null leaves
  /// the icon unnamed. An icon alone says nothing to a customer who cannot see
  /// it, so every customer-facing icon button passes this. The same rule
  /// AppButton keeps for its square form (rule 3), and the same wrap. Pass the
  /// localized string, never a literal (rule 2).
  final String? label;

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
    final button = AppPressable(
      enabled: onTap != null,
      haptic: haptic,
      child: SizedBox(
        width: AppSize.tapTarget,
        height: AppSize.tapTarget,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          // the tooltip names this control; without the role a reader hears the
          // name and the tap and nothing that says it can be pressed. Inside the
          // InkWell so the flag reaches the node carrying the name and the tap
          child: Semantics(
            button: true,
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
      ),
    );
    final label = this.label;
    // the same wrap AppButton and AppCartButton use: Tooltip carries the text
    // into the semantics node, so the control has a name and a long-press hint
    return label == null ? button : Tooltip(message: label, child: button);
  }
}
