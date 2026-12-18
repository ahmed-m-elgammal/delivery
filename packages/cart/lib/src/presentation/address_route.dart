import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:location/location.dart';
import 'package:orders/orders.dart';

import '../domain/address_autofill.dart';
import 'address_screen.dart';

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
