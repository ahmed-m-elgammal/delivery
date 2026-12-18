import 'package:material_ui/material_ui.dart';

/// The one text field for the whole app (AGENTS.md rule 3).
class AppTextField extends StatelessWidget {
  const AppTextField({
    required this.label,
    this.controller,
    this.focusNode,
    this.keyboardType,
    this.obscureText = false,
    this.enabled = true,
    this.hint,
    this.helper,
    this.error,
    this.maxLines = 1,
    this.maxLength,
    this.textDirection,
    this.autofillHints,
    this.onChanged,
    super.key,
  });

  /// Already-localized label.
  final String label;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final bool obscureText;

  /// False renders the field disabled (no-op control convention,
  /// MVVM audit A14).
  final bool enabled;

  /// Already-localized hint shown while the field is empty and the
  /// label has floated (focused). For guidance that must be visible at
  /// rest, use [helper] instead (B13).
  final String? hint;

  /// Already-localized guidance always visible under the field.
  final String? helper;

  /// Already-localized error shown under the field and turning the
  /// outline to the error color (invalid promo code on the cart).
  final String? error;

  /// Line count; values above 1 render a multi-line box (the special
  /// request note on checkout).
  final int maxLines;

  /// Input cap (the special request note caps at 200 until the
  /// backend lands).
  final int? maxLength;

  /// Forces the direction of the editable text, for a value that reads left to
  /// right inside an Arabic screen: a phone number's leading + otherwise jumps
  /// to the end of the line. The label still follows the screen's direction.
  final TextDirection? textDirection;

  /// What the OS may fill this field with (WCAG 1.3.5): a phone field says
  /// [AutofillHints.telephoneNumber] so the keyboard offers the customer's own
  /// number instead of making them type it again.
  final List<String>? autofillHints;

  /// Change callback for editable fields.
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      enabled: enabled,
      controller: controller,
      focusNode: focusNode,
      keyboardType: keyboardType,
      obscureText: obscureText,
      maxLines: maxLines,
      maxLength: maxLength,
      textDirection: textDirection,
      autofillHints: autofillHints,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        errorText: error,
        // one line clips the invalid-promo message in English
        errorMaxLines: 2,
        // the cap stays enforced but the counter is hidden, so the
        // field reads as one clean box (B14)
        counterText: '',
        border: const OutlineInputBorder(),
      ),
    );
  }
}
