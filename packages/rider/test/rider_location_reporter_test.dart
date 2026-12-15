import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:rider/rider.dart';

/// A device that answers with the fixes it was given, then repeats the last
/// one, so a steady state is expressible in one line.
class _Source implements PositionSource {
  _Source(this._fixes);

  final List<PositionFix?> _fixes;
  int calls = 0;

  @override
  Future<PositionFix?> position() async {
    calls++;
    if (_fixes.isEmpty) return null;
    return _fixes.length == 1 ? _fixes.first : _fixes.removeAt(0);
  }
}

/// The server's answers, in order, then the last one forever.
class _Reports implements RiderLocationRepository {
  _Reports([this._answers = const []]);

  final List<Object> _answers;
  final List<Map<String, Object?>> calls = [];

  @override
  Future<RiderLocationReport> report({
    required double latitude,
    required double longitude,
    double? accuracyM,
    DateTime? takenAt,
  }) async {
    calls.add({
      'lat': latitude,
      'lng': longitude,
      'accuracy': accuracyM,
      'taken_at': takenAt,
    });
    if (_answers.isEmpty) {
      return const RiderLocationReport(stored: true, intervalS: 30);
    }
    final next = _answers.length == 1 ? _answers.first : _answers.removeAt(0);
    if (next is Exception) throw next;
    return next as RiderLocationReport;
  }
}

PositionFix _fix({
  double lat = 30.0,
  double lng = 31.2,
  double? accuracy = 20,
  DateTime? at,
}) =>
    PositionFix(
      point: LocationFix(latitude: lat, longitude: lng),
      accuracyM: accuracy,
      takenAt: at,
    );

void main() {
  test('the first send stores the position and takes the cadence the server names', () async {
    final reports = _Reports([
      const RiderLocationReport(stored: true, intervalS: 30, maxAccuracyM: 200),
    ]);
    final reporter = RiderLocationReporter(
      reports: reports,
      device: _Source([_fix()]),
    );

    await reporter.start();

    expect(reports.calls, hasLength(1));
    expect(reports.calls.single['lat'], 30.0);
    expect(reports.calls.single['lng'], 31.2);
    expect(reports.calls.single['accuracy'], 20);
    expect(reporter.interval, const Duration(seconds: 30));
    expect(reporter.running, isTrue);
    reporter.stop();
  });

  test('an offline answer stops the loop, and a later send does nothing', () async {
    final reports = _Reports([
      const RiderLocationReport(
        stored: false,
        reason: RiderLocationReason.offline,
        intervalS: 30,
      ),
    ]);
    final reporter = RiderLocationReporter(
      reports: reports,
      device: _Source([_fix()]),
    );

    await reporter.start();
    expect(reporter.running, isFalse);

    await reporter.sendNow();
    expect(reports.calls, hasLength(1), reason: 'a stopped loop sends nothing');
  });

  test('an unset interval stops the loop instead of inventing a cadence', () async {
    final reports = _Reports([
      const RiderLocationReport(
        stored: false,
        reason: RiderLocationReason.notConfigured,
      ),
    ]);
    final reporter = RiderLocationReporter(
      reports: reports,
      device: _Source([_fix()]),
    );

    await reporter.start();

    expect(reporter.running, isFalse);
    expect(reporter.interval, isNull);
  });

  test('the cadence is the number the server answered, clamp included', () async {
    final reports = _Reports([
      const RiderLocationReport(stored: true, intervalS: 5),
      const RiderLocationReport(stored: true, intervalS: 300),
    ]);
    final reporter = RiderLocationReporter(
      reports: reports,
      device: _Source([_fix()]),
    );

    await reporter.start();
    expect(reporter.interval, const Duration(seconds: 5),
        reason: 'the server clamped a 1 second setting to 5, and the app obeys it');

    await reporter.sendNow();
    expect(reporter.interval, const Duration(seconds: 300),
        reason: 'a setting of 10000 seconds arrives as 300');
    reporter.stop();
  });

  test('a fix with no usable point is never sent', () async {
    final reports = _Reports();
    final reporter = RiderLocationReporter(
      reports: reports,
      device: _Source([_fix(lat: 0, lng: 0)]),
    );

    await reporter.start();

    expect(reports.calls, isEmpty, reason: 'the (0,0) before a fix is not a place');
    expect(reporter.running, isTrue, reason: 'the next tick asks the device again');
    reporter.stop();
  });

  test('a fix worse than the accuracy the server named is skipped without a round trip',
      () async {
    final reports = _Reports([
      const RiderLocationReport(stored: true, intervalS: 30, maxAccuracyM: 200),
    ]);
    final reporter = RiderLocationReporter(
      reports: reports,
      device: _Source([_fix(), _fix(accuracy: 500)]),
    );

    await reporter.start();
    expect(reports.calls, hasLength(1));

    await reporter.sendNow();
    expect(reports.calls, hasLength(1),
        reason: 'a 500 m fix is worse than the 200 m the server stores');
    expect(reporter.running, isTrue);
    reporter.stop();
  });

  test('a refused account stops the loop for good', () async {
    final reports = _Reports([const NotARiderException()]);
    final reporter = RiderLocationReporter(
      reports: reports,
      device: _Source([_fix()]),
    );

    await reporter.start();

    expect(reporter.running, isFalse);
    await reporter.sendNow();
    expect(reports.calls, hasLength(1));
  });

  test('a failed send keeps the loop going', () async {
    final reports = _Reports([Exception('no network')]);
    final reporter = RiderLocationReporter(
      reports: reports,
      device: _Source([_fix()]),
    );

    await reporter.start();

    expect(reporter.running, isTrue, reason: 'a tunnel is not a reason to stop');
    expect(reporter.interval, isNull, reason: 'nothing was learned from a failure');
    reporter.stop();
  });

  test('the background stops the loop and the foreground brings it back', () async {
    final reports = _Reports([
      const RiderLocationReport(stored: true, intervalS: 30),
    ]);
    final reporter = RiderLocationReporter(
      reports: reports,
      device: _Source([_fix()]),
    );

    await reporter.start();
    expect(reporter.running, isTrue);

    reporter.pause();
    expect(reporter.running, isFalse, reason: 'no GPS while the app is not in front');

    reporter.resume();
    await pumpEventQueue();
    expect(reporter.running, isTrue);
    expect(reports.calls, hasLength(2), reason: 'it reports again on coming back');
    reporter.stop();
  });

  test('stop is final: a rider the server called offline does not come back alone',
      () async {
    final reports = _Reports([
      const RiderLocationReport(
        stored: false,
        reason: RiderLocationReason.offline,
      ),
    ]);
    final reporter = RiderLocationReporter(
      reports: reports,
      device: _Source([_fix()]),
    );

    await reporter.start();
    reporter.resume();
    await pumpEventQueue();

    expect(reporter.running, isFalse);
    expect(reports.calls, hasLength(1),
        reason: 'only the pill going online starts it again');
  });
}
