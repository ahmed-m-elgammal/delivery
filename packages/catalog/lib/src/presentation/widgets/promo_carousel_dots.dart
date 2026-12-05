import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The promo carousel's dots (wireframe 1-home): the current card's dot
/// stretches into a pill in the brand colour and the rest stay small, so
/// the eye follows the card that just arrived. The change animates with
/// the tab timing, and stands still when motion is off.
class PromoCarouselDots extends StatelessWidget {
  const PromoCarouselDots({
    required this.count,
    required this.activeIndex,
    super.key,
  });

  /// How many cards the carousel holds; fewer than two draws nothing.
  final int count;

  /// Index of the card on screen.
  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    if (count < 2) return const SizedBox.shrink();
    final duration = AppMotion.resolve(context, AppMotion.tab);
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: duration,
              curve: AppMotion.enter,
              width: i == activeIndex ? AppSpacing.md : AppSpacing.sm,
              height: AppSpacing.sm,
              margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              decoration: BoxDecoration(
                color: i == activeIndex ? AppColors.primary : AppColors.border,
                borderRadius: BorderRadius.circular(AppSpacing.xs),
              ),
            ),
        ],
      ),
    );
  }
}
