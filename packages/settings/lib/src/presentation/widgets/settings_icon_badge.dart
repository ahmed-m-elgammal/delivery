import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The soft tinted circle in front of a settings row's title (profile
/// redesign, Ali 123035249): one icon per row, never bare on the card.
///
/// The default tint is the warm neutral token and the default glyph is the
/// primary text colour, not a brand one: the icon has to read at phone size
/// without competing with the toggle, which stays the strongest crimson on
/// the screen. A destructive row passes the soft error circle and the error
/// icon colour.
class SettingsIconBadge extends StatelessWidget {
  const SettingsIconBadge({
    required this.icon,
    this.tint = AppColors.neutralTint,
    this.iconColor = AppColors.textPrimary,
    super.key,
  });

  final IconData icon;
  final Color tint;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSize.iconBadge,
      height: AppSize.iconBadge,
      decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
      child: Icon(icon, size: AppIconSize.rowLeading, color: iconColor),
    );
  }
}
