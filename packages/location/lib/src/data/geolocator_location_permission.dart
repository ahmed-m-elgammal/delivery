import 'package:core/core.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/location_permission.dart';

/// The phone's own answer, through the platform's location service.
class GeolocatorLocationPermission implements LocationPermissionGate {
  const GeolocatorLocationPermission();

  @override
  Future<LocationPermissionState> state() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationPermissionState.servicesOff;
      }
      return _map(await Geolocator.checkPermission());
    } on Exception {
      // a platform that cannot answer is not a permission this app has
      return LocationPermissionState.denied;
    }
  }

  @override
  Future<LocationPermissionState> request() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationPermissionState.servicesOff;
      }
      // bounded: a dialog nobody answers must not leave the rider's tap waiting
      final answer =
          await Geolocator.requestPermission().timeout(AppDuration.locationFixWait);
      return _map(answer);
    } on Exception {
      return LocationPermissionState.denied;
    }
  }

  @override
  Future<void> openSettings(LocationPermissionState state) async {
    if (state == LocationPermissionState.servicesOff) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }

  static LocationPermissionState _map(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse =>
          LocationPermissionState.granted,
        LocationPermission.deniedForever => LocationPermissionState.deniedForever,
        LocationPermission.denied => LocationPermissionState.denied,
        // unableToDetermine and anything a later plugin adds
        _ => LocationPermissionState.denied,
      };
}
