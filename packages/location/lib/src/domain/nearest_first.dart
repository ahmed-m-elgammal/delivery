import 'distanced.dart';
import 'geo_distance.dart';
import 'location_fix.dart';

/// Nearest first. Items without a usable pin keep their original order at the
/// end, and ties keep theirs, so a list never reshuffles between rebuilds. One
/// distance is computed per item.
List<Distanced<T>> sortNearest<T>(
  Iterable<T> items,
  LocationFix? origin,
  LocationFix? Function(T item) pointOf,
) {
  final rows = <({T item, double? km, int index})>[];
  var index = 0;
  for (final item in items) {
    final point = pointOf(item);
    final usable =
        origin != null && origin.isUsable && point != null && point.isUsable;
    rows.add((
      item: item,
      km: usable ? haversineKm(origin, point) : null,
      index: index++,
    ));
  }
  rows.sort((a, b) {
    final ka = a.km;
    final kb = b.km;
    if (ka == null && kb == null) return a.index.compareTo(b.index);
    if (ka == null) return 1;
    if (kb == null) return -1;
    final byDistance = ka.compareTo(kb);
    return byDistance != 0 ? byDistance : a.index.compareTo(b.index);
  });
  return [for (final row in rows) Distanced(row.item, row.km)];
}
