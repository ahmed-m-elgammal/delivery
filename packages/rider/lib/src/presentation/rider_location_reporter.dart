import 'dart:async';

import 'package:core/core.dart';

import '../domain/rider_location.dart';
import '../domain/rider_order.dart';
import '../domain/rider_position_source.dart';

/// Sends the rider's position while they are online (0176).
///
/// The server is the authority on "online": every send answers stored or a
/// reason, and an `offline` answer stops the loop. The reporter never reads the
/// presence pill's flag itself, so the pill and the position cannot disagree.
/// The one thing the screen tells it is whether it is on screen at all
/// ([pause], [resume]) and whether the pill went online ([start]).
///
/// Battery, in one place:
///   * no background location permission, no foreground service and no stream:
///     one fix per interval, asked for at the moment it is sent, so nothing
///     touches the GPS between sends;
///   * the loop stops when the app is not in the foreground, and again when the
///     server says the rider is offline, so a phone in a pocket spends nothing;
///   * the cost of the gap is stated where it lands: a rider whose app is in
///     the background stops reporting, their last position ages, and the pool
///     sorts by it until they come back. Background tracking needs
///     ACCESS_BACKGROUND_LOCATION plus a foreground service, a store review and
///     a real battery cost, and is not part of this.
///
/// The loop is deliberately dumb about the cadence: the server answers the
/// interval the setting holds, already clamped, and the reporter uses that
/// number. There is no timer value in this class except the probe in
/// [AppDuration.riderLocationProbe], used only until the first answer arrives.
class RiderLocationReporter {
  RiderLocationReporter({
    required RiderLocationRepository reports,
    required RiderPositionSource device,
  })  : _reports = reports,
        _device = device;

  final RiderLocationRepository _reports;
  final RiderPositionSource _device;

  Timer? _timer;
  bool _wanted = false;
  bool _running = false;
  bool _sending = false;
  Duration? _interval;
  double? _maxAccuracyM;

  /// True while the loop is live: a send is in flight or one is scheduled.
  bool get running => _running;

  /// The cadence the server last named. Null until the first answer.
  Duration? get interval => _interval;

  /// Starts the loop: one send now, then one per interval the server names.
  /// Safe to call twice, which is what the pill does on every online write.
  Future<void> start() async {
    if (_wanted) return;
    _wanted = true;
    _running = true;
    await sendNow();
  }

  /// The app went to the background. The loop stops, and [resume] brings it
  /// back only if the rider was reporting: a rider the server called offline
  /// does not come back on its own.
  void pause() => _halt();

  /// The app came back to the foreground.
  void resume() {
    if (!_wanted || _running) return;
    _running = true;
    unawaited(sendNow());
  }

  /// The screen is gone. Nothing restarts the loop but [start].
  void stop() {
    _wanted = false;
    _halt();
  }

  /// One send: the device's position, the gates the app can apply without a
  /// round trip, then the report. The timer calls this; a test calls it too.
  Future<void> sendNow() async {
    if (!_running || _sending) return;
    _sending = true;
    _timer?.cancel();
    _timer = null;
    try {
      final fix = await _device.position();
      // no permission, location switched off, or no signal: a normal answer.
      // The next tick asks the device again, which is one local call, and the
      // rider loses nothing but the distance on the cards.
      if (fix == null || !fix.isUsable) {
        _schedule();
        return;
      }
      final accuracy = fix.accuracyM;
      final gate = _maxAccuracyM;
      if (accuracy != null && gate != null && accuracy > gate) {
        // worse than the server stores: skip it without spending a round trip
        _schedule();
        return;
      }
      final at = fix.takenAt;
      final interval = _interval;
      if (at != null && interval != null && DateTime.now().difference(at) > interval * 3) {
        // the device handed back a fix from before the last send
        _schedule();
        return;
      }
      try {
        final answer = await _reports.report(
          latitude: fix.latitude,
          longitude: fix.longitude,
          accuracyM: accuracy,
          takenAt: at,
        );
        final named = _cadence(answer.intervalS);
        if (named != null) _interval = named;
        final serverGate = answer.maxAccuracyM;
        if (serverGate != null) _maxAccuracyM = serverGate;
        if (!answer.stored &&
            (answer.reason == RiderLocationReason.offline ||
                answer.reason == RiderLocationReason.notConfigured)) {
          // not online, or no interval configured. Neither changes while the
          // app sits there, so the loop stops until the pill says otherwise.
          _wanted = false;
          _halt();
          return;
        }
      } on NotARiderException {
        _wanted = false;
        _halt();
        return;
      } on NotSignedInException {
        _wanted = false;
        _halt();
        return;
      } on Object {
        // a lift, a tunnel, a server restart: keep the cadence and try again on
        // the next tick. A failed send is not a reason to stop reporting.
      }
      _schedule();
    } finally {
      _sending = false;
    }
  }

  void _schedule() {
    if (!_running) return;
    _timer?.cancel();
    _timer = Timer(
      _interval ?? AppDuration.riderLocationProbe,
      () => unawaited(sendNow()),
    );
  }

  void _halt() {
    _running = false;
    _timer?.cancel();
    _timer = null;
  }

  static Duration? _cadence(int? seconds) =>
      seconds == null || seconds <= 0 ? null : AppDuration.seconds(seconds);
}
