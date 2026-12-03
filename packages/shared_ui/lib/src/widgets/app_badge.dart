import 'package:material_ui/material_ui.dart';

/// Count or dot badge anchored to a child, for carts and notifications.
class AppBadge extends StatelessWidget {
  const AppBadge({required this.child, this.count, super.key});

  final Widget child;

  /// Null shows a plain dot, a number shows the count.
  final int? count;

  @override
  Widget build(BuildContext context) {
    if (count == null) {
      return Badge(child: child);
    }
    return Badge.count(count: count!, child: child);
  }
}
