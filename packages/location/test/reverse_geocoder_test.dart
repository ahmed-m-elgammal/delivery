import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';

/// What the address form asks, and what it refuses to do with the answer.
///
/// The transport is not here: the function is reached through the app's own
/// Supabase client, and the test that pins the method, the body and the
/// Authorization header lives with that client (app/test). This file pins what
/// is asked for and what the form is allowed to make of the reply, and both
/// answers are null rather than a failure: the address form works without a
/// geocode, so a provider that is down, slow or unconfigured costs the customer
/// nothing but the typing they do today.
void main() {
  const arish = LocationFix(latitude: 31.1316, longitude: 33.8033);

  FunctionReverseGeocoder asking(Future<Object?> Function(String, Map<String, Object?>) invoke) =>
      FunctionReverseGeocoder(invoke);

  test('the point is sent as a function name and a body, not a query string', () async {
    String? name;
    Map<String, Object?>? body;
    final place = await FunctionReverseGeocoder((function, arguments) async {
      name = function;
      body = arguments;
      return {
        'road': 'شارع الساحه',
        'houseNumber': '12',
        'area': 'الساحة',
        'city': 'Arish',
      };
    }).at(arish);

    expect(name, 'reverse-geocode');
    expect(body, {'lat': 31.1316, 'lon': 33.8033});
    expect(place, isNotNull);
    expect(place!.line, '12 شارع الساحه');
    expect(place.areaName, 'الساحة');
  });

  test('a road with no number is still a line', () async {
    final place = await asking(
      (_, _) async => {'road': 'شارع اسيوط', 'city': 'Arish'},
    ).at(arish);
    expect(place!.line, 'شارع اسيوط');
  });

  test('a city with no street is not a line, and says what it knows', () async {
    // the common answer in central Arish: the town, no street named
    final place = await asking(
      (_, _) async => {'road': null, 'houseNumber': null, 'area': null, 'city': 'Arish'},
    ).at(arish);
    expect(place, isNotNull, reason: 'the city is what the form says it found');
    expect(place!.line, isNull, reason: 'a city is not a street');
    expect(place.areaName, 'Arish');
  });

  test('nothing at all is null, not an empty place', () async {
    final place = await asking((_, _) async => <String, Object?>{}).at(arish);
    expect(place, isNull);
  });

  test('a failing function costs the customer nothing', () async {
    expect(await asking((_, _) async => throw StateError('down')).at(arish), isNull);
    expect(await asking((_, _) async => 'not a map').at(arish), isNull);
    expect(await asking((_, _) async => null).at(arish), isNull);
  });

  test('an answer slower than the app wait is a null, not a spinner', () async {
    final geocoder = FunctionReverseGeocoder(
      (_, _) => Completer<Object?>().future,
      timeout: const Duration(milliseconds: 10),
    );
    expect(await geocoder.at(arish), isNull);
  });

  test('the point a device reports before it has a fix is not asked about', () async {
    var asked = false;
    final place = await asking((_, _) async {
      asked = true;
      return <String, Object?>{};
    }).at(const LocationFix(latitude: 0, longitude: 0));
    expect(place, isNull);
    expect(asked, isFalse);
  });
}
