import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';

/// The producer side of the coverage check: what an archive's header turns
/// into. The widget tests hand a box in and prove what the screen does with it;
/// these prove the two lines that read the header, which is where a file with
/// no bounds could silently become a file that covers nothing.
void main() {
  test('a header that wrote no bounds is null, not a box of no ground', () {
    // a PMTiles header with unset bounds reads back as 0,0 at both corners
    expect(
      MapCoverage.fromHeader(minLat: 0, minLon: 0, maxLat: 0, maxLon: 0),
      isNull,
      reason: 'a file that did not say must still draw the map it was given',
    );
  });

  test('a header that states its bounds keeps them', () {
    final box = MapCoverage.fromHeader(
      minLat: 29.90,
      minLon: 32.20,
      maxLat: 31.52,
      maxLon: 34.93,
    );

    expect(box, isNotNull);
    expect(box!.covers(lat: 31.1316, lon: 33.7984), isTrue, reason: 'Arish');
    expect(box.covers(lat: 30.05, lon: 31.24), isFalse, reason: 'Cairo');
  });

  test('a box stated the wrong way round is null too', () {
    expect(
      MapCoverage.fromHeader(
        minLat: 31.52,
        minLon: 34.93,
        maxLat: 29.90,
        maxLon: 32.20,
      ),
      isNull,
    );
  });
}
