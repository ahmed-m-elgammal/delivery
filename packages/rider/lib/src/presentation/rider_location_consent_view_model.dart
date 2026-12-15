import 'package:flutter/foundation.dart';
import '../domain/rider_location_permission.dart';

/// Whether the rider's position may be sent, as the pill and the caption draw
/// it. Never guessed: [unknown] until the phone has been asked.
enum RiderLocationConsent {
  /// Not read yet. Nothing is drawn and nothing is asked.
  unknown,

  /// The app may read the position.
  granted,

  /// Refused, and the app may still ask.
  off,

  /// Refused for good: only the phone's own settings can change it.
  blocked,

  /// The phone's location service is off.
  servicesOff,
}

/// The permission state behind the sheet and the caption.
///
/// It asks nothing on its own: the screen shows the sheet on the rider's tap,
/// and only then does [ask] reach the system dialog. There is no second switch
/// anywhere: the stop is Go offline, which the pill already has, and a rider
/// cannot be online and untracked by choice.
class RiderLocationConsentViewModel extends ChangeNotifier {
  RiderLocationConsentViewModel({required this.gate});

  final RiderPermissionGate gate;

  RiderLocationConsent _state = RiderLocationConsent.unknown;
  bool _busy = false;
  bool _disposed = false;

  RiderLocationConsent get state => _state;
  bool get busy => _busy;

  /// The position is being sent while the app is open.
  bool get sharing => _state == RiderLocationConsent.granted;

  /// The sheet may be shown: the phone can still be asked. A refusal for good
  /// and a phone with location switched off are not questions, they are
  /// sentences, and the caption says which.
  bool get canAsk =>
      _state == RiderLocationConsent.off || _state == RiderLocationConsent.unknown;

  /// Reads the phone's answer. Called on the first build of the pill and on
  /// every resume, because the rider can change it in the settings and come
  /// back.
  Future<void> load() async {
    if (_busy) return;
    _busy = true;
    _notify();
    try {
      _state = _map(await gate.state());
    } on Object {
      // a phone that will not answer is a permission this app does not have
      _state = RiderLocationConsent.off;
    }
    _busy = false;
    _notify();
  }

  /// The system dialog, once.
  Future<void> ask() async {
    if (_busy) return;
    _busy = true;
    _notify();
    try {
      _state = _map(await gate.request());
    } on Object {
      _state = RiderLocationConsent.off;
    }
    _busy = false;
    _notify();
  }

  /// Opens the screen that can change it, then reads the answer again.
  Future<void> openSettings() async {
    if (_busy) return;
    _busy = true;
    _notify();
    try {
      await gate.openSettings(_mappedState());
      _state = _map(await gate.state());
    } on Object {
      // nothing changed, and the caption keeps saying so
    }
    _busy = false;
    _notify();
  }

  RiderLocationPermission _mappedState() => switch (_state) {
        RiderLocationConsent.granted => RiderLocationPermission.granted,
        RiderLocationConsent.blocked => RiderLocationPermission.deniedForever,
        RiderLocationConsent.servicesOff => RiderLocationPermission.servicesOff,
        RiderLocationConsent.off ||
        RiderLocationConsent.unknown =>
          RiderLocationPermission.denied,
      };

  static RiderLocationConsent _map(RiderLocationPermission state) =>
      switch (state) {
        RiderLocationPermission.granted => RiderLocationConsent.granted,
        RiderLocationPermission.denied => RiderLocationConsent.off,
        RiderLocationPermission.deniedForever => RiderLocationConsent.blocked,
        RiderLocationPermission.servicesOff => RiderLocationConsent.servicesOff,
      };

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
