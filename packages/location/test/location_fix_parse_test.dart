import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';

/// A run's own point, written as "latitude,longitude": the map check and the
/// bench builds are told where to open, so neither build names a place itself.
void main() {
  test('two numbers, with or without spaces, are a point', () {
    const expected = LocationFix(latitude: 31.1316, longitude: 33.7984);
    expect(LocationFix.tryParse('31.1316,33.7984'), expected);
    expect(LocationFix.tryParse(' 31.1316 , 33.7984 '), expected);
  });

  test('nothing, one number, a word or an impossible point is no point', () {
    for (final text in <String>[
      '',
      '31.1316',
      '31.1316,',
      ',33.7984',
      'lat,lon',
      '31.1316,33.7984,1',
      '95,10',
      '0,0',
    ]) {
      expect(
        LocationFix.tryParse(text),
        isNull,
        reason: 'parsed "$text" into a point',
      );
    }
  });
}
