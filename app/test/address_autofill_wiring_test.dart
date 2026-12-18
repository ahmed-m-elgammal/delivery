import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:mobile/features/customer/address_autofill.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:test_harness/test_harness.dart';

/// The transport of the address autofill, as the function really receives it.
///
/// The two halves used to test themselves: the Dart side answered 200 from a
/// mock that ignored the method, while the function accepted POST only. Every
/// call failed in production, twice over (a 405 and no Authorization header),
/// and both suites stayed green. This is the test that would have caught it: it
/// goes through the app's own Supabase client, so the method, the body and the
/// header are the ones the function will see.
void main() {
  const path = '/functions/v1/reverse-geocode';
  const arish = LocationFix(latitude: 31.1316, longitude: 33.8033);

  late RecordedPostgrest recorded;
  late SupabaseClient client;

  FunctionReverseGeocoder geocoder({int status = 200, String? body}) {
    recorded = RecordedPostgrest(
      {path: body ?? jsonEncode({'road': 'شارع الساحه', 'city': 'Arish'})},
      status: status,
    );
    client = SupabaseClient(
      'https://recorded.supabase.co',
      'anon-key',
      httpClient: recorded,
    );
    addTearDown(client.dispose);
    return FunctionReverseGeocoder(functionInvoker(client));
  }

  test('the call is a POST with a JSON body, and carries the token', () async {
    final place = await geocoder().at(arish);
    final request = recorded.requestTo(path);

    expect(request.method, 'POST');
    expect(jsonDecode(request.body), {'lat': 31.1316, 'lon': 33.8033});
    expect(
      request.headers['authorization'],
      'Bearer anon-key',
      reason: 'the function keeps its JWT check on, so the call has to carry one',
    );
    expect(request.headers['apikey'], 'anon-key');
    expect(
      request.url.queryParameters,
      isEmpty,
      reason: 'a body, not the query string that never matched the function',
    );
    expect(place?.line, 'شارع الساحه');
  });

  test('a refused call is nothing, not an error the form shows', () async {
    // the old client turned any non-200 into null; this one still does, but the
    // function now answers 405 for the shape the old client sent, so the
    // refusal is the thing worth pinning
    final place = await geocoder(
      status: 405,
      body: jsonEncode({'error': 'method_not_allowed'}),
    ).at(arish);

    expect(place, isNull);
    expect(recorded.requestTo(path).method, 'POST', reason: 'never a GET');
  });

  test('an unconfigured function is nothing, not a guess', () async {
    final place = await geocoder(
      status: 503,
      body: jsonEncode({'error': 'geocoder_not_configured', 'worker': null}),
    ).at(arish);

    expect(place, isNull);
  });
}
