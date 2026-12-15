import 'package:core/core.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/location_fix.dart';
import '../domain/position_fix.dart';
import '../domain/position_source.dart';

/// The device's position, through the platform's location service.
///
/// One fix per call, with the platform's own accuracy and timestamp, and the
/// ask bounded by [AppDuration.locationFixWait]: a request that never returns
/// would leave the rider's loop waiting on a dialog nobody answered.
class GeolocatorPositionSource implements PositionSource {
  const GeolocatorPositionSource();

  @override
  Future<PositionFix?> position() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      // read, never asked: the ask is the sheet's (RiderLocationSheet), shown
      // once on the rider's tap on Go online. A system dialog appearing under a
      // rider mid-delivery, because a tick came round, is not a question.
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: AppDuration.locationFixWait,
        ),
      );
      return PositionFix(
        point: LocationFix(
          latitude: position.latitude,
          longitude: position.longitude,
        ),
        accuracyM: position.accuracy,
        takenAt: position.timestamp,
      );
    } on Exception {
      // a refused permission or a timeout is a "no fix" answer, not a crash
      return null;
    }
  }
}
