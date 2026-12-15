import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_location_watcher.dart';
import 'package:rider/src/presentation/rider_presence_view_model.dart';

import 'support/fake_account.dart';
import 'support/fake_shift.dart';

/// A device with no fix: the loop is what is under test, not the round trip.
class _Source implements RiderPositionSource {
  int calls = 0;

  @override
  Future<RiderPosition?> position() async {
    calls++;
    return null;
  }
}

class _Reports implements RiderLocationRepository {
  int calls = 0;

  @override
  Future<RiderLocationReport> report({
    required double latitude,
    required double longitude,
    double? accuracyM,
    DateTime? takenAt,
  }) async {
    calls++;
    return const RiderLocationReport(stored: true, intervalS: 30);
  }
}

class _Gate implements RiderPermissionGate {
  _Gate(this.state_);

  RiderLocationPermission state_;
  int requests = 0;

  @override
  Future<RiderLocationPermission> state() async => state_;

  @override
  Future<RiderLocationPermission> request() async {
    requests++;
    state_ = RiderLocationPermission.granted;
    return state_;
  }

  @override
  Future<void> openSettings(RiderLocationPermission state) async {}
}

Widget _app({
  required RiderPresenceViewModel presence,
  required RiderLocationReporter reporter,
  required RiderPermissionGate gate,
}) =>
    MaterialApp(
      localizationsDelegates: RiderLocalizations.localizationsDelegates,
      supportedLocales: RiderLocalizations.supportedLocales,
      home: RiderLocationScope(
        gate: gate,
        reporter: reporter,
        child: RiderLocationWatcher(
          presence: presence,
          child: const SizedBox.shrink(),
        ),
      ),
    );

void main() {
  testWidgets('the loop starts when the presence moves to online, from anywhere',
      (tester) async {
    final account = FakeAccount(online: false);
    final presence = RiderPresenceViewModel(
      account: account,
      shifts: FakeShifts(shift: FakeShifts.open(online: false)),
      hasUnfinished: () => false,
      isHidden: () => false,
    );
    final source = _Source();
    final reporter = RiderLocationReporter(reports: _Reports(), device: source);
    await tester.pumpWidget(_app(
      presence: presence,
      reporter: reporter,
      gate: _Gate(RiderLocationPermission.granted),
    ));
    expect(reporter.running, isFalse, reason: 'offline: nothing to send');

    // the same call a shift screen makes; there is no tap on the pill here
    await presence.goOnline();
    await tester.pumpAndSettle();

    expect(reporter.running, isTrue,
        reason: 'the move to online starts the loop, whatever moved it');
    expect(source.calls, 1, reason: 'and it asked the device at once');
    reporter.stop();
  });

  testWidgets('a granted permission asks nothing: no sheet, just the loop',
      (tester) async {
    final account = FakeAccount(online: false);
    final presence = RiderPresenceViewModel(
      account: account,
      shifts: FakeShifts(shift: FakeShifts.open(online: false)),
      hasUnfinished: () => false,
      isHidden: () => false,
    );
    final gate = _Gate(RiderLocationPermission.granted);
    final reporter = RiderLocationReporter(reports: _Reports(), device: _Source());
    await tester.pumpWidget(_app(
      presence: presence,
      reporter: reporter,
      gate: gate,
    ));

    await presence.goOnline();
    await tester.pumpAndSettle();

    expect(find.text('Share your location while you work'), findsNothing);
    expect(gate.requests, 0);
    expect(reporter.running, isTrue);
    reporter.stop();
  });

  testWidgets('a refusal the phone can still ask about gets one sheet, once',
      (tester) async {
    final account = FakeAccount(online: false);
    final presence = RiderPresenceViewModel(
      account: account,
      shifts: FakeShifts(shift: FakeShifts.open(online: false)),
      hasUnfinished: () => false,
      isHidden: () => false,
    );
    final gate = _Gate(RiderLocationPermission.denied);
    final reporter = RiderLocationReporter(reports: _Reports(), device: _Source());
    await tester.pumpWidget(_app(
      presence: presence,
      reporter: reporter,
      gate: gate,
    ));

    await presence.goOnline();
    await tester.pumpAndSettle();
    expect(find.text('Share your location while you work'), findsOneWidget,
        reason: 'the sheet comes before the system dialog');

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(gate.requests, 1, reason: 'the one button goes on to the phone dialog');
    expect(reporter.running, isTrue, reason: 'the loop starts either way');

    // off and on again in the same run: no second sheet
    await presence.goOffline();
    await tester.pumpAndSettle();
    await presence.goOnline();
    await tester.pumpAndSettle();
    expect(find.text('Share your location while you work'), findsNothing,
        reason: 'asked once a run, and the caption is the standing way to fix it');
    reporter.stop();
  });
}
