import 'package:material_ui/material_ui.dart';

/// The one text field for the whole app (AGENTS.md rule 3).
class AppTextField extends StatelessWidget {
  const AppTextField({
    required this.label,
    this.controller,
    this.keyboardType,
    this.obscureText = false,
    this.enabled = true,
    this.hint,
    this.maxLines = 1,
    this.onChanged,
    super.key,
  });

  /// Already-localized label.
  final String label;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final bool obscureText;

  /// False renders the field disabled (no-op control convention,
  /// MVVM audit A14).
  final bool enabled;

  /// Already-localized hint shown while the field is empty.
  final String? hint;

  /// Line count; values above 1 render a multi-line box (the special
  /// request note on checkout).
  final int maxLines;

  /// Change callback for editable fields.
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      enabled: enabled,
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      maxLines: maxLines,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
      ),
    );
  }
}
