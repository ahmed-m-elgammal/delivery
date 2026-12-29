import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../domain/location_fix.dart';
import '../domain/map_coverage.dart';

/// The ground a map's archive actually holds, and the two things a screen does
/// about the ground it does not.
///
/// The archive is a regional extract, so outside the box it states there are no
/// tiles at all: a camera there draws an empty grid, and an empty grid that
/// calls itself a map is a lie the customer pays for when they confirm a point
/// on it. So the box is used twice - to keep the camera, and with it the pin,
/// on ground that exists, and to say plainly when the point is somewhere the
/// map has never been.
///
/// One object rather than two helpers because the two answers have to agree: a
/// screen that said "not on the map" and then let the camera roam there would
/// be contradicting itself.
class MapGround {
  const MapGround(this.coverage);

  /// The box the archive states, or null when it states none. Null holds
  /// everything: a file that did not say is not a file that covers nothing.
  final MapCoverage? coverage;

  /// Whether the archive has tiles under [point].
  bool holds(LocationFix point) =>
      coverage == null ||
      coverage!.covers(lat: point.latitude, lon: point.longitude);

  /// [point] moved to the nearest point the archive does hold, so a tap past
  /// the edge resolves to the edge and the pin is never a point the map is not
  /// on.
  LocationFix nearest(LocationFix point) {
    final box = coverage;
    if (box == null) return point;
    return LocationFix(
      latitude: point.latitude.clamp(box.minLat, box.maxLat),
      longitude: point.longitude.clamp(box.minLon, box.maxLon),
    );
  }

  /// What keeps the middle of the camera - and so the pin - inside the box.
  ///
  /// The middle, not the edges: a viewport at the end of the file still shows
  /// ground past it, which is what the end of any map looks like. The point
  /// under the pin is the one that has to be real, and this is what makes it
  /// so: the customer cannot pan the pin off the end of the archive and then
  /// confirm it.
  CameraConstraint get constraint {
    final box = coverage;
    if (box == null) return const CameraConstraint.unconstrained();
    return CameraConstraint.containCenter(
      bounds: LatLngBounds(
        LatLng(box.minLat, box.minLon),
        LatLng(box.maxLat, box.maxLon),
      ),
    );
  }
}
