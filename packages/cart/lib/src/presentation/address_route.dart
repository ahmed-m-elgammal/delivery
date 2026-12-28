import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:location/location.dart';
import 'package:orders/orders.dart';

import '../domain/address_autofill.dart';
import 'address_screen.dart';
import 'profile_gate_screen.dart';

/// Opens the address screen with everything this build has for it.
///
/// One builder, used by both places checkout needs an address screen: an order
/// with no address, and a customer adding another. Two builders is how the two
/// paths drift apart.
Future<CustomerAddress?> openAddressScreen(
  BuildContext context, {
  required OrderPlacement? placement,
  required LocationService? locationService,
  AddressAutofill? autofill,
  AddressBook? addressBook,
}) {
  if (placement == null || locationService == null) {
    return Future<CustomerAddress?>.value();
  }
  return Navigator.of(context).push<CustomerAddress>(
    AppPageRoute<CustomerAddress>(
      builder: (_) => AddressScreen(
        placement: placement,
        locationService: locationService,
        autofill: autofill,
        addressBook: addressBook,
      ),
    ),
  );
}

/// What the address step's Add new address opened, and what came of it.
typedef AddressStepOutcome = ({CustomerAddress? address, bool gateOpened});

/// The address step's way in to a new address.
///
/// A profile missing a name or phone cannot save an address at all - the form
/// would take the refusal and leave the customer with no way forward - so the
/// complete-profile gate opens instead, which asks for exactly what is missing
/// and saves the address with it. A read that fails is not a missing profile:
/// the form can still try.
Future<AddressStepOutcome> openAddressForStep(
  BuildContext context, {
  required OrderPlacement? placement,
  required LocationService? locationService,
  AddressAutofill? autofill,
  AddressBook? addressBook,
}) async {
  if (placement != null && locationService != null) {
    var incomplete = false;
    try {
      incomplete = !(await placement.profileStatus()).complete;
    } on Object {
      incomplete = false;
    }
    if (incomplete) {
      if (!context.mounted) return (address: null, gateOpened: false);
      final done = await Navigator.of(context).push<bool>(
        AppPageRoute<bool>(
          builder: (_) => ProfileGateScreen(
            placement: placement,
            locationService: locationService,
          ),
        ),
      );
      return (address: null, gateOpened: done == true);
    }
  }
  if (!context.mounted) return (address: null, gateOpened: false);
  final saved = await openAddressScreen(
    context,
    placement: placement,
    locationService: locationService,
    autofill: autofill,
    addressBook: addressBook,
  );
  return (address: saved, gateOpened: false);
}
