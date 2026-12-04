import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/notifications_localizations.dart';
import '../domain/push_message.dart';
import '../domain/push_service.dart';
import 'push_status_line.dart';

/// Wraps the signed-in home. It registers this phone's token (when push is
/// already allowed), shows a status push that arrives while the app is open,
/// and sends a tapped push to [onOpenOrder]. With no [service] (a demo build,
/// or push unavailable) it shows the child untouched.
class PushHost extends StatefulWidget {
  const PushHost({
    required this.child,
    required this.onOpenOrder,
    this.service,
    super.key,
  });

  final Widget child;
  final PushService? service;
  final void Function(PushMessage message) onOpenOrder;

  @override
  State<PushHost> createState() => _PushHostState();
}

class _PushHostState extends State<PushHost> {
  final _subscriptions = <StreamSubscription<PushMessage>>[];

  @override
  void initState() {
    super.initState();
    final service = widget.service;
    if (service == null) return;
    unawaited(service.start());
    _subscriptions
      ..add(service.foreground.listen(_showBanner))
      ..add(service.opened.listen(widget.onOpenOrder));
    WidgetsBinding.instance.addPostFrameCallback((_) => _openInitial());
  }

  Future<void> _openInitial() async {
    final message = await widget.service?.takeInitialMessage();
    if (message != null && mounted) widget.onOpenOrder(message);
  }

  void _showBanner(PushMessage message) {
    if (!mounted) return;
    final l10n = NotificationsLocalizations.of(context);
    AppSnackBar.show(context, pushStatusLine(l10n, message.statusCode));
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
