import 'package:core/core.dart';

import '../domain/location_fix.dart';
import '../domain/reverse_geocoder.dart';

/// The one call the address form makes: a function's name and the JSON body it
/// takes, answered with the decoded JSON.
///
/// A port, not an import. The app owns the Supabase client, and this module
/// must not depend on it (AGENTS.md rule 1), so the call arrives as this
/// typedef and is implemented once, in the app's wiring, where the client
/// already exists. It is also what makes the transport testable from both
/// ends: the test that pins the method, the body and the Authorization header
/// lives where the client is, and this module's test pins what is asked for.
typedef FunctionInvoke =
    Future<Object?> Function(String function, Map<String, Object?> body);

/// Asks our own reverse-geocode function, which owns the provider.
///
/// The app never talks to a geocoding provider directly: the function answers
/// in provider-neutral field names ([GeocodedPlace.fromJson]), so changing
/// provider is a server change and not a release.
class FunctionReverseGeocoder implements ReverseGeocoder {
  const FunctionReverseGeocoder(
    this._invoke, {
    this.functionName = 'reverse-geocode',
    this.timeout = AppDuration.geocodeWait,
  });

  final FunctionInvoke _invoke;

  /// The function's name, which is the only thing here that knows it.
  final String functionName;

  /// The last rung of the timeout ladder: longer than the function's own wait
  /// for the worker, so a slow answer fails there, where it is logged, rather
  /// than on the phone.
  final Duration timeout;

  @override
  Future<GeocodedPlace?> at(LocationFix point) async {
    // The (0, 0) a device reports before it has a fix is not a place, and a
    // point outside the world is not one either.
    if (!point.isUsable) return null;
    try {
      final answer = await _invoke(functionName, {
        'lat': point.latitude,
        'lon': point.longitude,
      }).timeout(timeout);
      return GeocodedPlace.fromJson(answer);
    } on Object {
      // a geocode is a convenience: nothing it does may reach the customer as
      // an error, and the form works without it
      return null;
    }
  }
}
