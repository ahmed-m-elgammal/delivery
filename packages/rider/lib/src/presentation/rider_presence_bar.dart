import 'package:material_ui/material_ui.dart';

import 'rider_home_view_model.dart';
import 'rider_location_watcher.dart';
import 'rider_online_pill.dart';
import 'rider_presence_view_model.dart';

/// The presence control, on the screen's frame above the tabs rather than
/// inside the Live one.
///
/// "Am I taking work" is not a fact about a tab. A rider reading his money or
/// his history is exactly the rider who has stopped watching the orders list,
/// and he still has to see at a glance whether the company can send him a
/// delivery. Same widget, same read, same dialog on all three tabs.
///
/// Built from the presence read alone: a failed orders read must not take the
/// control away from a rider who can still go online.
class RiderPresenceBar extends StatelessWidget {
  const RiderPresenceBar({
    required this.viewModel,
    required this.presence,
    required this.canCallSupport,
    super.key,
  });

  /// The orders read. The bar hides itself in the states where there is no
  /// rider to be online, so the header never outlives the session.
  final RiderHomeViewModel viewModel;

  /// The presence read itself. Null on a build without the account screens,
  /// which is a build with no pill.
  final RiderPresenceViewModel? presence;

  /// Whether a support number is configured: without one the dialog offers the
  /// switch alone rather than a tap that does nothing.
  final bool canCallSupport;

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
          ),
        ),
      },
    );
  }
}
