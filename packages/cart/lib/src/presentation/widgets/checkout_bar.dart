import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';
import '../cart_view_model.dart';
import '../checkout_steps.dart';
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
            // the server's own number when a refusal carried one (0366), so the
            // refusal line names what the server said, not the cart's guess
            serverTotalPiasters: viewModel.serverTotalPiasters,
            placing: viewModel.placing,
            refreshing: viewModel.refreshing || viewModel.quoteReading,
            linesChanged: viewModel.linesChanged,
            failed: viewModel.placementFailed,
            failureCode: viewModel.placementFailureCode,
            needsAddress: viewModel.needsAddress,
            needsProfile: viewModel.needsProfile,
            canFixProfile: canFixProfile,
            onPlaceOrder: onPlaceOrder,
            onAddAddress: onAddAddress,
            onOpenProfileGate: onOpenProfileGate,
          ),
        );
      },
    );
  }
}

/// The sticky bar on the first two steps: one Continue button, and above it the
/// line that says why it is waiting when it is.
///
/// A disabled button with no reason is a dead end, which is why the reason is
/// part of this widget rather than something each step remembers to draw.
class CheckoutContinueBar extends StatelessWidget {
  const CheckoutContinueBar({
    required this.onContinue,
    this.reason,
    this.note,
    super.key,
  });

  final VoidCallback onContinue;

  /// Why Continue is waiting, already localized; null means it is not.
  final String? reason;

  /// What the cart is doing, such as re-reading the live menu. It does not
  /// block anything: the confirm on the last step is what waits.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final reason = this.reason;
    final note = this.note;
    return CheckoutBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (note != null) ...[
            Text(
              note,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (reason != null) ...[
            Text(
              reason,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          AppButton(
            label: l10n.stepContinue,
            onPressed: reason == null ? onContinue : null,
          ),
        ],
      ),
    );
  }
}

/// The bar the checkout shows, chosen by the step in hand: Continue on the
/// first two, and the place-order button with its guards on the payment step,
/// which is the confirmation.
///
/// Nothing is drawn once the order is placed or the cart is empty: neither is a
/// step, and neither has anything left to do.
class CheckoutStepsBar extends StatelessWidget {
  const CheckoutStepsBar({
    required this.viewModel,
    required this.steps,
    required this.canFixProfile,
    required this.onAddAddress,
    required this.onOpenProfileGate,
    super.key,
  });

  final CartViewModel viewModel;
  final CheckoutSteps steps;

  /// The build has a backend, so the address and profile screens can open.
  final bool canFixProfile;

  final VoidCallback onAddAddress;
  final VoidCallback onOpenProfileGate;

  /// What the cart is doing right now, already localized, or null.
  String? _busyLine(CartLocalizations l10n) {
    if (viewModel.refreshing || viewModel.quoteReading) {
      return l10n.cartCheckingAvailability;
    }
    return viewModel.linesChanged ? l10n.cartLinesUpdated : null;
  }

  /// Why the address step cannot be left, already localized, or null when it
  /// can. A disabled Continue always has its reason drawn above it.
  String? _addressReason(CartLocalizations l10n) {
    if (steps.valid(CheckoutStep.address)) return null;
    if (viewModel.pickup) {
      return viewModel.parts.length > 1
          ? l10n.pickupBlockedOneVendor
          : l10n.pickupBlockedNoBranch;
    }
    return viewModel.selectedAddress == null ? l10n.addressNeedOne : null;
  }

  @override
  Widget build(BuildContext context) {
    if (viewModel.placedOrder != null || viewModel.isEmpty) {
      return const SizedBox.shrink();
    }
    switch (steps.step) {
      case CheckoutStep.cart:
        return CheckoutContinueBar(
          onContinue: steps.next,
          note: _busyLine(CartLocalizations.of(context)),
        );
      case CheckoutStep.address:
        return CheckoutContinueBar(
          reason: _addressReason(CartLocalizations.of(context)),
          onContinue: steps.next,
          note: _busyLine(CartLocalizations.of(context)),
        );
      case CheckoutStep.payment:
        return CheckoutBottomBar(
          viewModel: viewModel,
          canFixProfile: canFixProfile,
          onPlaceOrder: viewModel.placeOrder,
          onAddAddress: onAddAddress,
          onOpenProfileGate: onOpenProfileGate,
        );
    }
  }
}
