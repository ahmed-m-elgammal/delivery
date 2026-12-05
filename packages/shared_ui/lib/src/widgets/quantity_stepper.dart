import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_pressable.dart';

/// Plus/minus stepper for cart quantities. Each side shrinks under the
/// finger and ticks the selection haptic when the quantity changes.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    required this.value,
    required this.valueLabel,
    required this.onChanged,
    this.min = 1,
    this.max,
    super.key,
  });

  final int value;

  /// [value] formatted via AppNumberFormat (Arabic digits when Arabic).
  final String valueLabel;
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
            onPressed: (max == null || value < max!)
                ? () => onChanged(value + 1)
                : null,
          ),
        ),
      ],
    );
  }
}
