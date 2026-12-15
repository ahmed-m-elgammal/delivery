import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/rider_shift.dart';
import 'rider_home_view_model.dart';
import 'rider_location_watcher.dart';
import 'rider_online_pill.dart';
import 'rider_presence_view_model.dart';
import 'rider_shift_screen.dart';

/// The presence control, on the screen's frame above the tabs rather than
/// inside the Live one.
///
/// "Am I taking work" is not a fact about a tab. A rider reading his money or
/// his history is exactly the rider who has stopped watching the orders list,
/// and he still has to see at a glance whether the company can send him a
/// delivery - and whether the day he is being paid for is running.
///
/// Built from the presence read alone: a failed orders read must not take the
/// control away from a rider who can still start a shift.
class RiderPresenceBar extends StatelessWidget {
  const RiderPresenceBar({
    required this.viewModel,
    required this.presence,
    required this.canCallSupport,
    this.shifts,
    this.onOpenMoney,
    super.key,
  });

  /// The orders read. The bar hides itself in the states where there is no
  /// rider to be on shift, so the header never outlives the session.
  final RiderHomeViewModel viewModel;

  /// The presence read itself. Null on a build without the account screens,
  /// which is a build with no pill.
  final RiderPresenceViewModel? presence;

  /// Whether a support number is configured: without one the dialog offers the
  /// switch alone rather than a tap that does nothing.
  final bool canCallSupport;

  /// The rider's shift, for the screen the caption line opens. Null hides the
  /// way in: the bar then says the period without offering to show it.
  final RiderShiftRepository? shifts;

  /// Opens the money tab, from the shift's screen. Null on a build with no
  /// statement reader.
  final VoidCallback? onOpenMoney;

  /// The shift's own screen, pushed over the home. The bar reads itself again
  /// on the way back: the shift may have ended while that screen was up, and
  /// the state before it is not evidence of the state after.
  Future<void> _openShift(BuildContext context) async {
    final repo = shifts;
    final read = presence;
    if (repo == null || read == null) return;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) =>
            RiderShiftScreen(shifts: repo, onOpenMoney: onOpenMoney),
      ),
    );
    await read.load();
  }

  @override
  Widget build(BuildContext context) {
    final presence = this.presence;
    if (presence == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => switch (viewModel.status) {
        RiderHomeStatus.notARider ||
        RiderHomeStatus.signedOut => const SizedBox.shrink(),
        _ => RiderLocationWatcher(
          presence: presence,
          child: RiderOnlineHeader(
            viewModel: presence,
            canCallSupport: canCallSupport,
            onOpenShift: shifts == null ? null : () => _openShift(context),
          ),
        ),
      },
    );
  }
}
