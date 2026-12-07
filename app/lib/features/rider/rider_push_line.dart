import 'package:material_ui/material_ui.dart';
import 'package:notifications/notifications.dart';
import 'package:shared_ui/shared_ui.dart';

/// Says why the app opened when a push brought the rider here.
///
/// A bag push has no screen of its own: the order it belongs to is in the
/// rider's list, not on a page, so PushHost's launch message would otherwise
/// land on a no-op and the app would open with no explanation at all. The line
/// is the one the banner shows, said once.
class RiderPushLine extends StatefulWidget {
  const RiderPushLine({required this.pushed, required this.child, super.key});

  /// The message that opened the app, set by the wiring's onOpenOrder.
  final ValueNotifier<PushMessage?> pushed;

  final Widget child;

  @override
  State<RiderPushLine> createState() => _RiderPushLineState();
}

class _RiderPushLineState extends State<RiderPushLine> {
  @override
  void initState() {
    super.initState();
    widget.pushed.addListener(_say);
    // the launch message can arrive before this mounts, so look once as well
    WidgetsBinding.instance.addPostFrameCallback((_) => _say());
  }

  @override
  void dispose() {
    widget.pushed.removeListener(_say);
    super.dispose();
  }

  void _say() {
    final message = widget.pushed.value;
    if (message == null || !mounted) return;
    // once: the same line on every later build would be noise
    widget.pushed.value = null;
    final l10n = NotificationsLocalizations.of(context);
    AppSnackBar.show(context, pushLine(l10n, message));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
