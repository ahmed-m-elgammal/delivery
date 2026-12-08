import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';

class _Vendor {
  const _Vendor(this.id, this.point);
  final String id;
  final LocationFix? point;
}

const _arish = LocationFix(latitude: 31.1316, longitude: 33.7984);

void main() {
  test(
    'haversine: zero for the same point, about 111 km per degree of latitude',
    () {
      expect(haversineKm(_arish, _arish), 0);
      final degree = haversineKm(
        const LocationFix(latitude: 31, longitude: 33),
        const LocationFix(latitude: 32, longitude: 33),
      );
      expect(degree, closeTo(111.2, 0.3));
    },
  );

  test('nearest first, no pin last, ties keep their order', () {
    const vendors = [
      _Vendor('far', LocationFix(latitude: 31.3, longitude: 33.8)),
      _Vendor('none', null),
      _Vendor('near', LocationFix(latitude: 31.14, longitude: 33.8)),
      _Vendor('tie-a', LocationFix(latitude: 31.2, longitude: 33.8)),
      _Vendor('tie-b', LocationFix(latitude: 31.2, longitude: 33.8)),
      _Vendor('zero', LocationFix(latitude: 0, longitude: 0)),
    ];
    final rows = sortNearest(vendors, _arish, (v) => v.point);
    expect(rows.map((r) => r.item.id), [
      'near',
      'tie-a',
      'tie-b',
      'far',
      'none',
      'zero',
    ]);
    expect(rows.last.distanceKm, isNull);
    expect(rows.first.distanceKm, closeTo(1.0, 0.1));
  });

  test('with no origin nothing is reordered and nothing has a distance', () {
    const vendors = [
      _Vendor('a', LocationFix(latitude: 31.3, longitude: 33.8)),
      _Vendor('b', LocationFix(latitude: 31.14, longitude: 33.8)),
    ];
    final rows = sortNearest(vendors, null, (v) => v.point);
    expect(rows.map((r) => r.item.id), ['a', 'b']);
    expect(rows.every((r) => r.distanceKm == null), isTrue);
  });

  test('five thousand vendors sort in well under a second', () {
    final vendors = [
      for (var i = 0; i < 5000; i++)
        _Vendor(
          'v$i',
          LocationFix(
            latitude: 31 + (i % 97) / 500,
            longitude: 33.5 + (i % 89) / 300,
          ),
        ),
    ];
    final watch = Stopwatch()..start();
    final rows = sortNearest(vendors, _arish, (v) => v.point);
    watch.stop();
    expect(rows, hasLength(5000));
    expect(watch.elapsedMilliseconds, lessThan(500));
  });
}
