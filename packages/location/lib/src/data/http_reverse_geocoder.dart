import 'dart:convert';

import 'package:core/core.dart';
import 'package:http/http.dart' as http;

import '../domain/location_fix.dart';
import '../domain/reverse_geocoder.dart';

/// Where the address autofill asks. Set at build time:
/// `--dart-define=GEOCODE_URL=https://<project>.supabase.co/functions/v1/reverse-geocode`.
///
/// Empty means the app has no geocoder and the address form behaves exactly as
/// it does without this feature: the point is saved, the street is typed.
const geocodeEndpoint = String.fromEnvironment('GEOCODE_URL');

/// Asks our own endpoint, which owns the provider.
///
/// The app never talks to a geocoding provider directly: the endpoint answers
/// in provider-neutral field names ([GeocodedPlace.fromJson]), so changing
/// provider is a server change and not a release.
class HttpReverseGeocoder implements ReverseGeocoder {
  const HttpReverseGeocoder({
    this.endpoint = geocodeEndpoint,
    this.timeout = AppDuration.geocodeWait,
    this.client,
  });

  final String endpoint;
  final Duration timeout;

  /// Test seam; null creates one per request and closes it.
  final http.Client? client;

  @override
  Future<GeocodedPlace?> at(
    LocationFix point, {
    required String language,
  }) async {
    if (endpoint.isEmpty || !point.isUsable) return null;
    final uri = Uri.parse(endpoint).replace(
      queryParameters: {
        'lat': point.latitude.toStringAsFixed(6),
        'lon': point.longitude.toStringAsFixed(6),
        'lang': language,
      },
    );
    final own = client == null;
    final http.Client http_ = client ?? http.Client();
    try {
      final response = await http_.get(uri).timeout(timeout);
      if (response.statusCode != 200) return null;
      return GeocodedPlace.fromJson(
        jsonDecode(utf8.decode(response.bodyBytes)),
      );
    } on Object {
      // a geocode is a convenience: nothing it does may reach the customer as
      // an error, and the form works without it
      return null;
    } finally {
      if (own) http_.close();
    }
  }
}
