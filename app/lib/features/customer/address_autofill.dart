import 'package:cart/cart.dart';
import 'package:location/location.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Whether this build has the address autofill in it.
///
/// Off unless a lane passes `--dart-define=ADDRESS_AUTOFILL=true`. Every lane
/// that ships passes `=false`, and `tools/check_release_defines.sh` fails a lane
/// that does not: the switch used to be the presence of a `GEOCODE_URL` define,
/// which three lanes passed and two did not, so the same code shipped on in the
/// Play build and off in a Shorebird Android patch with nothing failing either
/// way.
const addressAutofillEnabled = bool.fromEnvironment('ADDRESS_AUTOFILL');

/// The call the geocoder makes, over a Supabase client.
///
/// The app is the only place with a client, so it is the only place that
/// implements the port: `packages/location` keeps the typedef and never imports
/// supabase (AGENTS.md rule 1). Taking the client as an argument is also what
/// lets the transport test hand in a client that records the request.
FunctionInvoke functionInvoker(SupabaseClient client) =>
    (function, body) async {
      final response = await client.functions.invoke(function, body: body);
      return response.data;
    };

/// What the address form fills itself from in this build, or null when the
/// switch is off.
///
/// The client is the app's own, so the call carries the customer's token and the
/// function's JWT check stays on; the provider key never reaches the phone.
AddressAutofill? addressAutofill() {
  if (!addressAutofillEnabled) return null;
  return AddressAutofill(
    geocoder: FunctionReverseGeocoder(
      functionInvoker(Supabase.instance.client),
    ),
    corrections: PrefsAddressCorrections(),
  );
}
