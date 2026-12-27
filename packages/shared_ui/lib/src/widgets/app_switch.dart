import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The one switch for the whole app (AGENTS.md rule 3).
///
/// A row draws it as its trailing control, so the switch never carries a label
/// of its own; a switch that stands alone passes [label] and a screen reader
/// says what it turns on. Its colours come from the theme's switch theme, which
/// is where the off state is stated in neutral colours - Material's own default
/// would take this scheme's crimson outline and read as on while it is off.
class AppSwitch extends StatelessWidget {
  const AppSwitch({
    required this.value,
    required this.onChanged,
    this.label,
    super.key,
  });

  final bool value;

  /// Null draws the switch disabled, which is what a control waiting on a read
  /// or a permission looks like.
  final ValueChanged<bool>? onChanged;

  /// The spoken name for a switch with no visible label beside it; null when
  /// the row it sits in names it.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final control = Switch(value: value, onChanged: onChanged);
    final label = this.label;
    return Semantics(
      label: label,
      child: ConstrainedBox(
        // the whole 48-point target, not only the pill: the thumb is a small
        // thing to hit on a phone
        constraints: const BoxConstraints(
          minWidth: AppSize.tapTarget,
          minHeight: AppSize.tapTarget,
        ),
        child: Center(widthFactor: 1, heightFactor: 1, child: control),
      ),
    );
  }
}
