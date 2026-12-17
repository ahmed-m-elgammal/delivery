import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app_icon_button.dart';

/// Cart icon button with its count badge (MVVM audit A7: one place; all browse
/// headers share it).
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
    this.tooltip,
    super.key,
  });

  /// Bind the shared cart summary without copying the badge's listener into
  /// every header. If no source is configured, use the supplied static count.
  static Widget listening<T>({
    required ValueListenable<T>? source,
    required int Function(T value) countOf,
    int fallbackCount = 0,
    VoidCallback? onTap,
    Color? background,
    Color foreground = AppColors.primary,
    double iconSize = AppIconSize.overlayIcon,
    String? tooltip,
  }) {
    Widget button(int count) => AppCartButton(
      count: count,
      onTap: onTap,
      background: background,
      foreground: foreground,
      iconSize: iconSize,
      tooltip: tooltip,
    );
    if (source == null) return button(fallbackCount);
    return ValueListenableBuilder<T>(
      valueListenable: source,
      builder: (_, value, _) => button(countOf(value)),
    );
  }

  final int count;
  final VoidCallback? onTap;
  final String? tooltip;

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
    final button = SizedBox(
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
    final labelForAction = tooltip;
    return labelForAction == null
        ? button
        : Tooltip(message: labelForAction, child: button);
  }
}
