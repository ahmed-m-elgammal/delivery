import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_pressable.dart';

/// Plus/minus stepper for cart quantities. Each side shrinks under the
/// finger and ticks the selection haptic when the quantity changes.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    required this.value,
    required this.valueLabel,
    required this.decreaseLabel,
    required this.increaseLabel,
    required this.onChanged,
    this.min = 1,
    this.max,
    super.key,
  });

  final int value;

  /// [value] formatted via AppNumberFormat (Arabic digits when Arabic).
  final String valueLabel;

  /// Names the minus control for a screen reader and on a long press. It has to
  /// say what it changes: "Add" on every row of a menu is worse than no label,
  /// because it sounds like it worked. The row's caller knows the item, so it
  /// builds the sentence and this widget only carries it.
  final String decreaseLabel;

  /// Names the plus control; the same rule as [decreaseLabel].
  final String increaseLabel;

  final ValueChanged<int> onChanged;
  final int min;
  final int? max;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppPressable(
          enabled: value > min,
          haptic: AppHaptic.selection,
          child: IconButton(
            icon: const Icon(Icons.remove_rounded),
            tooltip: decreaseLabel,
            onPressed: value > min ? () => onChanged(value - 1) : null,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          // The new number pops in over the old one, so a tap on + or - reads
          // as the count changing rather than the text being swapped.
          child: AnimatedSwitcher(
            duration: AppMotion.resolve(context, AppMotion.valueMorph),
            switchInCurve: AppMotion.enter,
            switchOutCurve: AppMotion.exit,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.8, end: 1).animate(animation),
                child: child,
              ),
            ),
            child: Text(
              valueLabel,
              key: ValueKey<String>(valueLabel),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
        AppPressable(
          enabled: max == null || value < max!,
          haptic: AppHaptic.selection,
          child: IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: increaseLabel,
            onPressed: (max == null || value < max!)
                ? () => onChanged(value + 1)
                : null,
          ),
        ),
      ],
    );
  }
}
