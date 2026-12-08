import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';

/// The three ways a point can be chosen on the picker, at the level that
/// decides whether the confirm button arms: a tap on the pin itself, a tap
/// elsewhere, and the case where the map has already reported the same point.
void main() {
  const centre = LocationFix(latitude: 31.1316, longitude: 33.7984);

  test('a tap on the pin arms the confirm', () {
    // the map is already on this point, so no position change will fire
    expect(tapReportsPoint(centre, centre), isFalse);
    // ... which is why the first tap reports it itself
    expect(tapReportsPoint(centre, null), isTrue);
  });

  test('a tap elsewhere reports its own point', () {
    const tapped = LocationFix(latitude: 31.14, longitude: 33.81);
    expect(tapReportsPoint(tapped, centre), isTrue);
  });
}
