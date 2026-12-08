import 'package:core/core.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/location_fix.dart';
import '../domain/location_service.dart';

/// The device's own location, through the platform's location service.
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<LocationFix?> currentFix() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        // asked once, here, on the customer's own tap. The dialog itself can
        // sit there unanswered (no tap, screen off), and the request never
        // returns, so the button would spin forever: the whole ask is bounded
        // and an unanswered one is a "no fix" answer.
        permission = await Geolocator.requestPermission()
            .timeout(AppDuration.locationFixWait);
      }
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
      return LocationFix(
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } on Exception {
      // a refused permission or a timeout is a "no fix" answer, not a crash
      return null;
    }
  }
}
