import 'package:material_ui/material_ui.dart';

/// One confirmation dialog for the whole app; callers pass localized text.
abstract final class AppDialog {
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required String body,
    List<Widget> actions = const [],
  }) {
    return showDialog<T>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: actions,
      ),
    );
  }
}
