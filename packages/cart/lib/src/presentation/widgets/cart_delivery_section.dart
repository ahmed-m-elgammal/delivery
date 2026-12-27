import 'package:material_ui/material_ui.dart';

import '../cart_view_model.dart';
import 'deliver_to_card.dart';
import 'pickup_point_card.dart';

/// Where a delivery order goes: the address card the rider reads, or the branch
/// a pickup order is collected from.
///
/// Split out of `CartScreen` because the screen is at the line cap and this is
/// the one section that answers a single question. A layout only: the address,
/// the branch and whether pickup is allowed are the view model's.
class CartDeliverySection extends StatelessWidget {
  const CartDeliverySection({
    super.key,
    required this.viewModel,
    required this.addressLine,
    this.etaLine,
    this.scheduledFor,
    this.onChange,
  });

  final CartViewModel viewModel;

  /// Shown until a saved address is picked, exactly as the screen passed it.
  final String addressLine;
  final String? etaLine;

  /// The time the customer scheduled this order for; null when it is for now.
  /// The card then says the chosen time instead of the ASAP estimate (0352).
  final DateTime? scheduledFor;

  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final address = viewModel.selectedAddress;
    // a pickup order is collected from the branch, so the address card and the
    // delivery fee are not part of it (0045)
    if (viewModel.pickup) {
      final vendor = viewModel.parts.first.vendor;
      return PickupPointCard(
        branchName: vendor.branchName ?? '',
        branchAddress: vendor.branchAddress ?? '',
      );
    }
    return DeliverToCard(
      addressLine: address?.line ?? addressLine,
      addressLabel: address?.label,
      etaLine: etaLine,
      scheduledFor: scheduledFor,
      onChange: viewModel.canPickAddress ? onChange : null,
    );
  }
}
