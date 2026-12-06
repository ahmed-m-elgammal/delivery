import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../domain/rider_order.dart';
import '../domain/rider_order_actions.dart';
import 'rider_home_view_model.dart';
import 'rider_order_card.dart';
import 'rider_states.dart';

/// The open deliveries, oldest ready first, under a banner that says when the
/// figures on them are from before the last poll.
class RiderHomeList extends StatelessWidget {
  const RiderHomeList({
    required this.viewModel,
    required this.onRefresh,
    required this.onOpen,
    this.actions,
    super.key,
  });

  final RiderHomeViewModel viewModel;
  final Future<void> Function() onRefresh;
  final Future<void> Function(RiderOrder order, RiderOrderActions actions)
  onOpen;
  final RiderOrderActions? actions;

  @override
  Widget build(BuildContext context) {
    final now = viewModel.serverTime!;
    return Column(
      children: [
        // pinned above the list: a rider looking at the third card still sees it
        if (viewModel.stale) const RiderStaleBanner(),
        Expanded(
          child: AppRefreshIndicator(
            onRefresh: onRefresh,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                for (final order in viewModel.orders)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: RiderOrderCard(
                      order: order,
                      now: now,
                      onTap: actions == null
                          ? null
                          : () => onOpen(order, actions!),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
