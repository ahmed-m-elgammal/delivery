import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../cart_view_model.dart';
import 'checkout_actions.dart';

/// The sticky bar at the bottom of checkout: one place order button that stays
/// on screen while the page scrolls, so the action never sits below three cards
/// on a small phone.
class CheckoutBar extends StatelessWidget {
  const CheckoutBar({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border, width: AppSize.hairline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: child,
        ),
      ),
    );
  }
}

/// The sticky bar and what stands in it: the Place order button with the
/// server's total, the line that says why it is waiting, and the way out of a
/// missing address or an incomplete profile. Hidden once the order is placed
/// and on an empty cart, which has nothing to order.
class CheckoutBottomBar extends StatelessWidget {
  const CheckoutBottomBar({
    required this.viewModel,
    required this.canFixProfile,
    required this.onPlaceOrder,
    required this.onAddAddress,
    required this.onOpenProfileGate,
    super.key,
  });

  final CartViewModel viewModel;

  /// The build has a backend, so the address and profile screens can open.
  final bool canFixProfile;

  final VoidCallback onPlaceOrder;
  final VoidCallback onAddAddress;
  final VoidCallback onOpenProfileGate;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: viewModel,
      builder: (context, _) {
        if (viewModel.placedOrder != null || viewModel.isEmpty) {
          return const SizedBox.shrink();
        }
        return CheckoutBar(
          child: CheckoutActions(
            totalPiasters: viewModel.summary.totalPiasters,
            placing: viewModel.placing,
            refreshing: viewModel.refreshing || viewModel.quoteReading,
            linesChanged: viewModel.linesChanged,
            failed: viewModel.placementFailed,
            failureCode: viewModel.placementFailureCode,
            needsAddress: viewModel.needsAddress,
            needsProfile: viewModel.needsProfile,
            canFixProfile: canFixProfile,
            pricingFailed: viewModel.quoteFailed,
            onPlaceOrder: onPlaceOrder,
            onAddAddress: onAddAddress,
            onOpenProfileGate: onOpenProfileGate,
          ),
        );
      },
    );
  }
}
