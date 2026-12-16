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

  /// The position the phone already knows, read once on open. It is not a pin:
  /// it only says where the map can open before the customer has chosen
  /// anything.
  LocationFix? _known;
  bool _locating = false;
  PinPickerFailure? _failure;
  bool _located = false;
  bool _disposed = false;

  LocationFix? get pin => _pin;

  /// Where the map opens when no point is chosen: the address's own point,
  /// else the position the phone already knows. Null when it has neither, and
  /// the picker then says so instead of opening the map on a guess.
  LocationFix? get centre => _pin ?? _known;
  bool get locating => _locating;
  PinPickerFailure? get failure => _failure;

  /// Whether the point came from this screen's "use my location", rather than
  /// from the address the picker opened on or from a tap on the map.
  ///
  /// The picker says "location found" only for this one: it is the only case
  /// where the customer did something that needs an answer, and saying it on
  /// open would be telling them about a point they did not choose.
  bool get located => _located;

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
    _located = false;
    _pin = point;
    _emit();
  }

  void clear() {
    _failure = null;
    _located = false;
    _pin = null;
    _emit();
  }

  /// Asks for the position the phone already knows, once, on open: no dialog
  /// and no wait for a fix, so nothing is asked of the customer. A phone that
  /// will not say leaves [centre] as it was, and the picker draws its own
  /// empty state.
  Future<void> openOnKnownPosition() async {
    if (_pin != null || _known != null) return;
    LocationFix? known;
    try {
      known = await _locationService.lastKnownFix();
    } on Object {
      known = null;
    }
    if (known == null || !known.isUsable) return;
    _known = known;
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
      _located = true;
    } else {
      _located = false;
      _failure = PinPickerFailure.unavailable;
    }
    _emit();
  }
}
