import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';

/// The request screen, every row a customer can hold, on the narrow phone: both
/// languages at text scale 1.0 and 1.3, 320 logical width (the smallest width
/// the app ships to, where the amber notice, the cooldown line and the two-line
/// body have the least room).
///
/// Seven cases, 28 frames. The screen decides whether a person can ask at all
/// (none, no phone, refused, refused inside the cooldown, revoked with no
/// button, approved), and none of it was ever looked at: the copy change in
/// #640 moved text nobody had seen rendered. The baselines in goldens/ are
/// committed and CI runs this file with the define on, so a pixel change fails
/// the build.
///
/// Locally the group is skipped unless asked for, because it needs the brand
/// fonts. Refresh the baselines with
///   flutter test test/rider_request_frames_test.dart --update-goldens \
///     --dart-define=RIDER_REQUEST_FRAMES=true
const _frames = bool.fromEnvironment('RIDER_REQUEST_FRAMES');

/// The row the account holds, as the screen reads it. The frames are about what
/// is drawn, so the fake answers one snapshot and its writes are never used.
class _Row implements RiderRequestRepository {
  const _Row(
    this.state, {
    this.phone = '01000000001',
    this.requestedAt,
    this.decidedAt,
  });

  final RiderRequestState state;
  final String? phone;
  final DateTime? requestedAt;
  final DateTime? decidedAt;

  @override
  Future<RiderRequestSnapshot> read() async => RiderRequestSnapshot(
    state: state,
    phone: phone,
    requestedAt: requestedAt,
    decidedAt: decidedAt,
  );

  @override
  Future<RiderRequestState> request() async => state;

  @override
  Future<void> cancel({required String generation}) async {}

  @override
  Future<RiderRequestState> readRole() async => state;
}

void main() {
  setUpAll(loadBrandFonts);

  final locales = {'en': const Locale('en'), 'ar': const Locale('ar')};
  final scales = {'1_0': 1.0, '1_3': 1.3};
  // A pinned clock, so a frame that prints a date and a frame that shows the
  // cooldown line are the same pixels tomorrow. The screen takes the clock for
  // exactly this reason.
  final now = DateTime(2026, 12, 15, 10);

  // One case per row the screen has an answer for. The two refused cases differ
  // only in when the decision landed: inside the 24-hour window the button is
  // held and the cooldown line is up, past it the person can ask again.
  final cases = <String, _Row Function()>{
    'none': () => const _Row(RiderRequestState.none),
    'no_phone': () => const _Row(RiderRequestState.none, phone: null),
    'requested': () => _Row(
      RiderRequestState.requested,
      requestedAt: now.subtract(const Duration(days: 2)),
    ),
    'rejected': () => _Row(
      RiderRequestState.rejected,
      decidedAt: now.subtract(const Duration(days: 3)),
    ),
    'rejected_cooldown': () => _Row(
      RiderRequestState.rejected,
      decidedAt: now.subtract(const Duration(hours: 2)),
    ),
    'revoked': () => _Row(
      RiderRequestState.revoked,
      decidedAt: now.subtract(const Duration(days: 5)),
    ),
    'approved': () => const _Row(RiderRequestState.approved),
  };

  group('rider request frames', skip: !_frames, () {
    for (final entry in cases.entries) {
      for (final lang in locales.entries) {
        for (final scale in scales.entries) {
          final name = 'rider_request_${entry.key}_${lang.key}_${scale.key}';
          testWidgets(name, (t) async {
            await pumpRider(
              t,
              RiderRequestScreen(
                repository: entry.value(),
                now: () => now,
                // the way out of a missing number, so the no-phone frame shows
                // the notice and the button that turns it on
                onAddPhone: () async {},
              ),
              locale: lang.value,
              scale: scale.value,
              width: 320,
              banner: false,
            );
            await t.pumpAndSettle();
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile('goldens/$name.png'),
            );
            frameRan('rider request frames $name');
            await t.pumpWidget(const SizedBox());
          });
        }
      }
    }
  });
}
