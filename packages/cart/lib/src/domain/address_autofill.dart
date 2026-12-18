import 'package:location/location.dart';

import 'address_corrections.dart';

/// What the address form needs from the app to fill itself: how a point is
/// named, and where a line the customer corrected is kept.
///
/// One value rather than two parameters, and null is the whole feature being
/// off in this build (`--dart-define=ADDRESS_AUTOFILL=false`, which every
/// release lane passes): the form then behaves exactly as it does without it,
/// the point saved and the street typed.
class AddressAutofill {
  const AddressAutofill({
    required this.geocoder,
    required this.corrections,
  });

  /// How a point is named: the app's own Supabase function, through a port
  /// this module never imports.
  final ReverseGeocoder geocoder;

  /// Where a correction is kept, on the device.
  final AddressCorrections corrections;
}
