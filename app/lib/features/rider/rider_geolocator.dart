import 'package:core/core.dart';
import 'package:geolocator/geolocator.dart';
import 'package:rider/rider.dart';

/// The device, over geolocator, behind the two seams the rider module owns.
///
/// They live here because this is the composition root, the way every other
/// rider service is wired: the rider module keeps the interface and never learns
/// which plugin answers it, and no package depends on the map module to get two
/// doubles. That also keeps the rider's graph free of the map's tile reader and
/// its zip pin, which is what the archive conflict between pmtiles and lottie
/// was about.
class GeolocatorRiderPositions implements RiderPositionSource {
  const GeolocatorRiderPositions();

  @override
  Future<RiderPosition?> position() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      // read, never asked: the ask is the sheet's, shown once when the rider
      // goes online (0176). A system dialog appearing under a rider
      // mid-delivery, because a tick came round, is not a question.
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
      return RiderPosition(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyM: position.accuracy,
        takenAt: position.timestamp,
      );
    } on Exception {
      // a refused permission or a timeout is a "no fix" answer, not a crash
      return null;
    }
  }
}

/// The phone's own answer about the permission, over geolocator.
class GeolocatorRiderPermission implements RiderPermissionGate {
  const GeolocatorRiderPermission();

  @override
  Future<RiderLocationPermission> state() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return RiderLocationPermission.servicesOff;
      }
      return _map(await Geolocator.checkPermission());
    } on Exception {
      // a platform that cannot answer is not a permission this app has
      return RiderLocationPermission.denied;
    }
  }

  @override
  Future<RiderLocationPermission> request() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return RiderLocationPermission.servicesOff;
      }
      // bounded: a dialog nobody answers must not leave the rider's tap waiting
      final answer =
          await Geolocator.requestPermission().timeout(AppDuration.locationFixWait);
      return _map(answer);
    } on Exception {
      return RiderLocationPermission.denied;
    }
  }

  @override
  Future<void> openSettings(RiderLocationPermission state) async {
    if (state == RiderLocationPermission.servicesOff) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }

  static RiderLocationPermission _map(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse =>
          RiderLocationPermission.granted,
        LocationPermission.deniedForever => RiderLocationPermission.deniedForever,
        LocationPermission.denied => RiderLocationPermission.denied,
        // unableToDetermine and anything a later plugin adds
        _ => RiderLocationPermission.denied,
      };
}
