import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_notifications.dart';
import 'rider_account_row.dart';

/// The rider's order notifications as one switch in his profile.
///
/// A rider who has only ever used the rider side was never asked for the
/// permission: the prompt sat on the customer's tracking screen, so his token
/// was never registered and a second bag on an order he carries (0130, 0133)
/// could not reach him. This switch is both the ask and the way back off, and
/// it shows what the phone allows rather than what was once asked for: a
/// refusal leaves it off and the row says where to allow it.
class RiderNotificationsRow extends StatefulWidget {
  const RiderNotificationsRow({required this.notifications, super.key});

  final RiderNotifications notifications;

  @override
  State<RiderNotificationsRow> createState() => _RiderNotificationsRowState();
}

class _RiderNotificationsRowState extends State<RiderNotificationsRow> {
  bool _enabled = false;
  bool _blocked = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var allowed = false;
    var refused = false;
    try {
      allowed = await widget.notifications.enabled();
      refused = await widget.notifications.blocked();
    } on Object {
      allowed = false;
      refused = false;
    }
    if (!mounted) return;
    setState(() {
      _enabled = allowed;
      // refused in an earlier session: the row explains itself on sight
      _blocked = refused && !allowed;
    });
  }

  Future<void> _set(bool enabled) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _blocked = false;
    });
    var applied = false;
    try {
      applied = await widget.notifications.setEnabled(enabled: enabled);
    } on Object {
      applied = false;
    }
    if (!mounted) return;
    setState(() {
      _enabled = applied;
      _busy = false;
      _blocked = enabled && !applied;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return RiderAccountRow(
      icon: Icons.notifications_rounded,
      label: l10n.riderNotificationsLabel,
      hint: _blocked
          ? l10n.riderNotificationsBlockedHint
          : l10n.riderNotificationsHint,
      onTap: _busy ? null : () => _set(!_enabled),
      trailing: AppSwitch(value: _enabled, onChanged: _busy ? null : _set),
    );
  }
}
