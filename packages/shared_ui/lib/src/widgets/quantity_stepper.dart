import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Plus/minus stepper for cart quantities.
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
        IconButton(
          icon: const Icon(Icons.remove_rounded),
          onPressed: value > min ? () => onChanged(value - 1) : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Text(
            valueLabel,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          icon: const Icon(Icons.add_rounded),
          onPressed: (max == null || value < max!)
              ? () => onChanged(value + 1)
              : null,
        ),
      ],
    );
  }
}
