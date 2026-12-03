import 'package:material_ui/material_ui.dart';

/// One snackbar for the whole app; pass localized messages.
abstract final class AppSnackBar {
  static void show(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    // repeated taps replace the message instead of queueing
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: isError ? scheme.error : null,
          content: Text(message),
        ),
      );
  }
}
