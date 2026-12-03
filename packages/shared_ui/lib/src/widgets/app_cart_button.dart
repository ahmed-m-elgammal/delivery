import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_badge.dart';
import 'app_icon_button.dart';

/// Cart icon button with its count badge (MVVM audit A7: one place;
/// home header and the vendor cover share it).
class AppCartButton extends StatelessWidget {
  const AppCartButton({
    required this.count,
    this.onTap,
    this.background,
    this.foreground = AppColors.primary,
    this.iconSize = AppIconSize.overlayIcon,
    super.key,
  });

  final int count;
  final VoidCallback? onTap;

  /// Circle behind the icon; null draws no circle (the home header
  /// keeps the bare icon and tints it with the text color).
  final Color? background;
  final Color foreground;

  /// Cart glyph size; the vendor cover keeps the 20px overlay icon,
  /// the home header passes AppIconSize.headerAction (24px, matching
  /// the approved #35 header).
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return AppBadge(
      count: count,
      child: AppIconButton(
        icon: Icons.shopping_cart_outlined,
        onTap: onTap,
        background: background,
        foreground: foreground,
        iconSize: iconSize,
      ),
    );
  }
}
