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
/// opening anything. That line comes from [RiderRequestRowViewModel]: the widget
/// renders what the model holds and never reads the backend itself.
class RiderRequestRow extends StatefulWidget {
  const RiderRequestRow({required this.onAddPhone, super.key});

  /// Opens the profile's phone field. A request needs a number Ali can ring, so
  /// the screen behind this row offers this when the account has none.
  final Future<void> Function()? onAddPhone;

  @override
  State<RiderRequestRow> createState() => _RiderRequestRowState();
}

class _RiderRequestRowState extends State<RiderRequestRow> {
  /// Null on a build with no backend to ask through: the row is not drawn.
  RiderRequestRowViewModel? _viewModel;

  @override
  void initState() {
    super.initState();
    final requests = riderRequests;
    if (requests != null) {
      _viewModel = RiderRequestRowViewModel(requests: requests)..load();
    }
  }

  @override
  void dispose() {
    _viewModel?.dispose();
    super.dispose();
  }

  String _hint(RiderLocalizations l10n, RiderRequestState? state) =>
      switch (state) {
        RiderRequestState.requested => l10n.riderRequestSentWaiting,
        RiderRequestState.rejected => l10n.riderRequestNotApproved,
        RiderRequestState.revoked => l10n.riderAccessOff,
        RiderRequestState.approved => l10n.riderModeLabel,
        _ => l10n.riderRequestRowHint,
      };

  Future<void> _open() async {
    final requests = riderRequests;
    final viewModel = _viewModel;
    if (requests == null || viewModel == null) return;
    await Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (_) => RiderRequestScreen(
          repository: requests,
          onAddPhone: widget.onAddPhone,
        ),
      ),
    );
    if (!mounted) return;
    // a request sent or cancelled on that screen changes this row's line; a code
    // redeemed on it turns driver mode on, and the gate holds that answer, so it
    // is told here rather than waiting for the next launch
    await viewModel.load();
    if (viewModel.state == RiderRequestState.approved) {
      riderApproved.value = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = _viewModel;
    if (viewModel == null) return const SizedBox.shrink();
    return ValueListenableBuilder<bool>(
      valueListenable: riderApproved,
      builder: (context, approved, _) {
        if (approved) return const SizedBox.shrink();
        return ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) {
            final l10n = RiderLocalizations.of(context);
            return SettingsRow(
              // every row on this screen carries one, and this row is built
              // here rather than in the settings module, so the icon is here
              leading: const SettingsIconBadge(
                icon: Icons.two_wheeler_rounded,
              ),
              title: l10n.riderRequestRowTitle,
              hint: _hint(l10n, viewModel.state),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _open,
            );
          },
        );
      },
    );
  }
}
