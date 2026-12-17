import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:location/location.dart';

/// The geocoder answers null instead of failing, and never turns a city name
/// into a street. Both are the difference between a helpful prefill and a rider
/// sent to the wrong street.
void main() {
  const arish = LocationFix(latitude: 31.1316, longitude: 33.8033);

  HttpReverseGeocoder asking(
    Future<http.Response> Function(http.Request request) handler, {
    String endpoint = 'https://example.test/reverse-geocode',
  }) => HttpReverseGeocoder(
    endpoint: endpoint,
    client: MockClient(handler),
  );

  test('a road and a number become one street line', () async {
    final geocoder = asking((request) async {
      expect(request.url.queryParameters['lat'], '31.131600');
      expect(request.url.queryParameters['lon'], '33.803300');
      expect(request.url.queryParameters['lang'], 'ar');
      return http.Response(
        jsonEncode({
          'road': 'شارع الساحه',
          'houseNumber': '12',
          'area': 'الساحة',
          'city': 'Arish',
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final place = await geocoder.at(arish, language: 'ar');
    expect(place, isNotNull);
    expect(place!.line, '12 شارع الساحه');
    expect(place.areaName, 'الساحة');
  });

  test('a road with no number is still a line', () async {
    final place = await asking(
      (_) async => http.Response(
        jsonEncode({'road': 'شارع اسيوط', 'city': 'Arish'}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    ).at(arish, language: 'ar');
    expect(place!.line, 'شارع اسيوط');
  });

  test('a city with no street is not a line', () async {
    // the real answer for central Arish: city, governorate, country, no road
    final place = await asking(
      (_) async => http.Response(
        jsonEncode({
          'road': null,
          'houseNumber': null,
          'area': null,
          'city': 'Arish',
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    ).at(arish, language: 'ar');
    expect(place, isNotNull, reason: 'the area is still worth a label');
    expect(place!.line, isNull, reason: 'a city is not a street');
    expect(place.areaName, 'Arish');
  });

  test('nothing at all is null, not an empty place', () async {
    final place = await asking(
      (_) async => http.Response('{}', 200),
    ).at(arish, language: 'en');
    expect(place, isNull);
  });

  test('an unconfigured endpoint asks nobody', () async {
    var asked = false;
    final place = await asking(
      (_) async {
        asked = true;
        return http.Response('{}', 200);
      },
      endpoint: '',
    ).at(arish, language: 'en');
    expect(place, isNull);
    expect(asked, isFalse);
  });

  test('a failing provider costs the customer nothing', () async {
    expect(
      await asking((_) async => http.Response('up', 502)).at(
        arish,
        language: 'ar',
      ),
      isNull,
    );
    expect(
      await asking((_) async => throw const SocketExceptionLike()).at(
        arish,
        language: 'ar',
      ),
      isNull,
    );
    expect(
      await asking((_) async => http.Response('not json', 200)).at(
        arish,
        language: 'ar',
      ),
      isNull,
    );
  });

  test('the point the device reports with no fix is not asked about', () async {
    var asked = false;
    final place = await asking((_) async {
      asked = true;
      return http.Response('{}', 200);
    }).at(const LocationFix(latitude: 0, longitude: 0), language: 'en');
    expect(place, isNull);
    expect(asked, isFalse);
  });
}

/// Stands in for a transport failure without importing dart:io into a test
/// that runs everywhere.
class SocketExceptionLike implements Exception {
  const SocketExceptionLike();
}
