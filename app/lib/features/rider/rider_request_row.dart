import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:settings/settings.dart';

import 'rider_wiring.dart';

/// The row in the customer's Account section that asks to become a rider.
///
/// It sits where the approved rider's row sits ([RiderModeRow]): one door, and
/// only one at a time. An approved rider sees the rider row instead, and a
/// build with no backend to ask through ([riderRequests] is null) draws
/// nothing.
///
/// The title stays the same in every state; the line under it says where the
/// request stands, so the person can see it from the Profile screen without
/// opening anything. A failed read leaves the plain line, which is still true.
class RiderRequestRow extends StatefulWidget {
  const RiderRequestRow({required this.onAddPhone, super.key});

  /// Opens the profile's phone field. A request needs a number Ali can ring, so
  /// the screen behind this row offers this when the account has none.
  final Future<void> Function()? onAddPhone;

  @override
  State<RiderRequestRow> createState() => _RiderRequestRowState();
}

class _RiderRequestRowState extends State<RiderRequestRow> {
  RiderRequestSnapshot? _snapshot;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    final requests = riderRequests;
    if (requests == null) return;
    try {
      final snapshot = await requests.read();
      if (mounted) setState(() => _snapshot = snapshot);
    } on Object {
      // the plain line stays; the screen behind the row reads again
    }
  }

  String _hint(RiderLocalizations l10n) => switch (_snapshot?.state) {
    RiderRequestState.requested => l10n.riderRequestSentWaiting,
    RiderRequestState.rejected => l10n.riderRequestNotApproved,
    RiderRequestState.revoked => l10n.riderAccessOff,
    _ => l10n.riderRequestRowHint,
  };

  Future<void> _open() async {
    final requests = riderRequests;
    if (requests == null) return;
    await Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (_) => RiderRequestScreen(
          repository: requests,
          onAddPhone: widget.onAddPhone,
        ),
      ),
    );
    if (!mounted) return;
    await _read();
  }

  @override
  Widget build(BuildContext context) {
    if (riderRequests == null) return const SizedBox.shrink();
    return ValueListenableBuilder<bool>(
      valueListenable: riderApproved,
      builder: (context, approved, _) {
        if (approved) return const SizedBox.shrink();
        final l10n = RiderLocalizations.of(context);
        return SettingsRow(
          // every row on this screen carries one, and this row is built here
          // rather than in the settings module, so the icon comes from here
          leading: const SettingsIconBadge(icon: Icons.two_wheeler_rounded),
          title: l10n.riderRequestRowTitle,
          hint: _hint(l10n),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: _open,
        );
      },
    );
  }
}
