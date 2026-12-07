import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_icon_button.dart';

/// Cart icon button with its count badge (MVVM audit A7: one place; the
/// home header and the vendor cover share it).
///
/// The badge is the cart's own count, so it appears the moment the cart
/// holds something and leaves when the cart empties: an empty cart shows
/// the bare icon, never a "0" sitting over it, and a cart that is being
/// re-read keeps its number instead of blinking to zero. A changed count
/// pops in rather than jumping.
///
/// It builds the badge itself instead of using [AppBadge] because it needs
/// the label to animate and the badge to hide at zero; [AppBadge] stays
/// the plain wrapper for every other caller.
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

  /// Counts above this read "99+", the same cap Material's own badge
  /// applies.
  static const int _maxCount = 99;

  @override
  Widget build(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;
    final label = count > _maxCount ? '$_maxCount+' : '$count';
    final duration = AppMotion.resolve(context, AppMotion.tab);
    // The badge is placed against the button's own box instead of being
    // left to Badge's corner alignment. That alignment works off the 48px
    // hit area, so the label sat a finger-width above and beside the 24px
    // glyph, and its offset mirrored with the text direction: past the right
    // edge of the header in English, out on the far left in Arabic. Every
    // screen that carries the cart showed it.
    return SizedBox(
      width: AppSize.tapTarget,
      height: AppSize.tapTarget,
      child: Stack(
        // the label may sit on the box's edge; never clip it away
        clipBehavior: Clip.none,
        children: [
          AppIconButton(
            icon: Icons.shopping_cart_rounded,
            onTap: onTap,
            background: background,
            foreground: foreground,
            iconSize: iconSize,
          ),
          if (count > 0)
            PositionedDirectional(
              // over the glyph's top corner and inside the hit area, on the
              // trailing side of the reading direction
              top: AppSpacing.xs,
              end: AppSpacing.xs,
              child: Badge(
                label: AnimatedSwitcher(
                  duration: duration,
                  switchInCurve: AppMotion.enter,
                  switchOutCurve: AppMotion.exit,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween<double>(
                        begin: AppMotion.countPop,
                        end: 1,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Text(
                    AppNumberFormat.digitsOf(label, languageCode),
                    key: ValueKey<int>(count),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
