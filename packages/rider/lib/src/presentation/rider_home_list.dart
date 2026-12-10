import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../domain/rider_order.dart';
import '../domain/rider_order_actions.dart';
import 'rider_home_view_model.dart';
import 'rider_job_card.dart';
import 'rider_states.dart';

/// The open deliveries, oldest ready first, under a banner that says when the
/// figures on them are from before the last poll.
///
/// Built as it is scrolled, not from a list of children: the poll lands every
/// 30 s and rebuilds this, so a rider carrying a long tail of open parts must
/// pay for the screenful rather than for everything the server sent.
class RiderHomeList extends StatelessWidget {
  const RiderHomeList({
    required this.viewModel,
    required this.onRefresh,
    required this.onOpen,
    this.actions,
    this.header,
    super.key,
  });

  final RiderHomeViewModel viewModel;
  final Future<void> Function() onRefresh;
  final Future<void> Function(RiderOrder order, RiderOrderActions actions)
  onOpen;
  final RiderOrderActions? actions;

  /// Drawn above the open deliveries and scrolling with them: the pool a rider
  /// claims from. Null leaves the list as the deliveries alone, and the builder
  /// then has exactly one item per order.
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final now = viewModel.serverTime!;
    final head = header;
    return Column(
      children: [
        // pinned above the list: a rider looking at the third card still sees it
        if (viewModel.stale) const RiderStaleBanner(),
        Expanded(
          child: AppRefreshIndicator(
            onRefresh: onRefresh,
            child: ListView.builder(
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: viewModel.jobs.length + (head == null ? 0 : 1),
              itemBuilder: (context, index) {
                if (head != null && index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: head,
                  );
                }
                // One card per order, not per bag: a two-bag order is one job
                // with two pickups.
                final job = viewModel.jobs[head == null ? index : index - 1];
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: RiderJobCard(
                    job: job,
                    now: now,
                    onOpenPickup: actions == null
                        ? null
                        : (part) => onOpen(part, actions!),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
