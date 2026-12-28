import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:location/location.dart';
import 'package:orders/orders.dart';

import '../domain/address_autofill.dart';
import 'address_route.dart';
import 'cart_view_model.dart';
import 'profile_gate_screen.dart';

/// The three ways out of checkout into another screen: the complete-profile
/// gate, and the two address paths (the payment bar's, which places the order
/// it blocked, and the address step's, which never places).
///
/// Its own object because the screen is at the file-size cap, and because each
/// of these is a route with an outcome rather than something the screen draws.
class CheckoutRoutes {
  CheckoutRoutes({
    required this.viewModel,
    this.placement,
    this.locationService,
    this.autofill,
    this.addressBook,
  });

  final CartViewModel viewModel;
  final OrderPlacement? placement;
  final LocationService? locationService;
  final AddressAutofill? autofill;
  final AddressBook? addressBook;

  /// The complete-profile gate: it asks only for what is missing.
  Future<void> openProfileGate(BuildContext context) async {
    final placement = this.placement;
    final service = locationService;
    if (placement == null || service == null) return;
    final done = await Navigator.of(context).push<bool>(
      AppPageRoute<bool>(
        builder: (_) =>
            ProfileGateScreen(placement: placement, locationService: service),
      ),
    );
    if (done == true) await viewModel.placeOrder();
  }

  /// The payment bar's path: saving an address places the order it blocked.
  Future<void> addAddressAndPlace(BuildContext context) async {
    final saved = await openAddressScreen(
      context,
      placement: placement,
      locationService: locationService,
      autofill: autofill,
      addressBook: addressBook,
    );
    if (saved != null) await viewModel.placeOrder();
  }

  /// The address step's path: the saved address becomes this order's, and the
  /// customer carries on. It never places the order, that is step 3.
  Future<void> addAddressForStep(BuildContext context) async {
    final outcome = await openAddressForStep(
      context,
      placement: placement,
      locationService: locationService,
      autofill: autofill,
      addressBook: addressBook,
    );
    final saved = outcome.address;
    if (saved != null) {
      viewModel.addressSaved(saved);
    } else if (outcome.gateOpened) {
      // the gate saved the address with the profile: read the list again so the
      // step shows what the customer just added
      viewModel.retryAddresses();
    }
  }
}
