import 'package:flutter/foundation.dart';

import '../domain/location_fix.dart';
import '../domain/location_service.dart';

enum PinPickerFailure { unavailable }

/// State of the pin picker: where the pin is, and the "use my location" action.
/// The view renders this and forwards taps; nothing here knows about widgets.
class PinPickerViewModel extends ChangeNotifier {
  PinPickerViewModel({
    required LocationService locationService,
    LocationFix? initial,
  }) : _locationService = locationService,
       _pin = (initial != null && initial.isUsable) ? initial : null;

  final LocationService _locationService;
  LocationFix? _pin;
  bool _locating = false;
  PinPickerFailure? _failure;
  bool _disposed = false;

  LocationFix? get pin => _pin;
  bool get locating => _locating;
  PinPickerFailure? get failure => _failure;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit() {
    // a fix can arrive after the screen is gone
    if (!_disposed) notifyListeners();
  }

  /// A tap or a drag on the map. A point the server would refuse is ignored.
  void setPin(LocationFix point) {
    if (!point.isUsable) return;
    _failure = null;
    _pin = point;
    _emit();
  }

  void clear() {
    _failure = null;
    _pin = null;
    _emit();
  }

  Future<void> useMyLocation() async {
    if (_locating) return;
    _locating = true;
    _failure = null;
    _emit();
    LocationFix? fix;
    try {
      fix = await _locationService.currentFix();
    } on Object {
      fix = null;
    }
    _locating = false;
    if (fix != null && fix.isUsable) {
      _pin = fix;
    } else {
      _failure = PinPickerFailure.unavailable;
    }
    _emit();
  }
}
