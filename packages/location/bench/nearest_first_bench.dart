// What nearest-first costs as the vendor list grows, so the claim "it works for
// a few hundred and breaks at a few thousand" is a number and not a hunch.
//
// Runs on the Dart VM with no Flutter: the sorting code it measures
// (sortNearest, haversineKm) is plain Dart. Both modes are run, and neither is
// "the app's number": the app ships AOT, but on two different machines the JIT
// came out faster than the AOT build at every size, so the AOT figure is not a
// ceiling on what the app pays and the JIT figure is not a debug artefact.
//   dart compile exe bench/nearest_first_bench.dart -o /tmp/nb && /tmp/nb
//   dart run bench/nearest_first_bench.dart
import 'dart:math' as math;

import 'package:location/src/domain/geo_distance.dart';
import 'package:location/src/domain/location_fix.dart';
import 'package:location/src/domain/nearest_first.dart';

const _origin = LocationFix(latitude: 31.1316, longitude: 33.7984);

class _Vendor {
  const _Vendor(this.point);

  final LocationFix point;
}

void main() {
  // One warm-up pass, so the first measured run is not paying for JIT warm-up
  // or for the allocator's first page faults.
  _measure(_vendors(200), 1);
  for (final n in <int>[100, 1000, 5000, 20000]) {
    final vendors = _vendors(n);
    final distanceOnly = _measure(vendors, 9, sort: false);
    final sorted = _measure(vendors, 9);
    // every run, not just the summary: a first run that is much slower than
    // the rest is a cold allocator, and a spread across all of them means the
    // machine was busy and the number is not worth quoting
    // ignore: avoid_print
    print(
      'SORT n=$n distance_ms=${distanceOnly.median.toStringAsFixed(3)} '
      'sort_ms=${sorted.median.toStringAsFixed(3)} '
      'sort_worst_ms=${sorted.worst.toStringAsFixed(3)} '
      'runs=[${sorted.runs.map((r) => r.toStringAsFixed(2)).join(', ')}]',
    );
  }
}

({double median, double worst, List<double> runs}) _measure(
  List<_Vendor> vendors,
  int runs, {
  bool sort = true,
}) {
  final times = <double>[];
  for (var i = 0; i < runs; i++) {
    final watch = Stopwatch()..start();
    if (sort) {
      final rows = sortNearest(vendors, _origin, (vendor) => vendor.point);
      if (rows.length != vendors.length) {
        throw StateError('sortNearest dropped a row');
      }
    } else {
      var sum = 0.0;
      for (final vendor in vendors) {
        sum += haversineKm(_origin, vendor.point);
      }
      if (sum < 0) throw StateError('distance sum went negative');
    }
    watch.stop();
    times.add(watch.elapsedMicroseconds / 1000);
  }
  final recorded = List<double>.of(times);
  times.sort();
  return (median: times[times.length ~/ 2], worst: times.last, runs: recorded);
}

/// Vendors scattered over a town-sized area around the launch city, the shape a
/// real catalog has: a dense middle and a sparse edge.
List<_Vendor> _vendors(int count) {
  final random = math.Random(7);
  return <_Vendor>[
    for (var i = 0; i < count; i++)
      _Vendor(
        LocationFix(
          latitude: _origin.latitude + (random.nextDouble() - 0.5) * 0.12,
          longitude: _origin.longitude + (random.nextDouble() - 0.5) * 0.12,
        ),
      ),
  ];
}
