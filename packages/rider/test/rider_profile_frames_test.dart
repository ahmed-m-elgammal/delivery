import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_deletion_screen.dart';
import 'package:rider/src/presentation/rider_profile_screen.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_account.dart';
import 'support/fake_orders.dart';

/// The Wave 1 frames (spec section 9): English and Arabic at text scale 1.0
/// and 1.3. Goldens are not committed with this change because they need a
/// Flutter toolchain. Produce them with
///   flutter test test/rider_profile_frames_test.dart --update-goldens \
///     --dart-define=RIDER_FRAMES=true
/// The group is skipped otherwise, so CI does not fail on missing files.
const _frames = bool.fromEnvironment('RIDER_FRAMES');

void main() {
  setUpAll(loadBrandFonts);

  final locales = {'en': const Locale('en'), 'ar': const Locale('ar')};
  final scales = {'1_0': 1.0, '1_3': 1.3};

  Widget profile(
    FakeAccount a, {
    RiderOrdersRepository? orders,
    bool call = false,
    String? version = '1.4.0',
  }) => RiderProfileScreen(
    services: RiderAccountServices(
      account: a,
      onLanguageSelected: (_) async {},
      support: RiderSupport(phone: call ? '+20100' : null),
      onCall: call ? (_) {} : null,
      onOpenLink: (_) {},
      versionLabel: version,
    ),
    orders: orders ?? FakeOrders([payload([], hasActivePart: false)]),
    onSignOut: () {},
  );

  final cases = <String, Future<void> Function(WidgetTester, Locale, double)>{
    'profile_full': (t, l, s) async => pumpRider(
      t,
      profile(
        FakeAccount(support: const RiderSupport(whatsapp: '201000000001')),
        call: true,
      ),
      locale: l,
      scale: s,
      banner: false,
    ),
    'profile_no_name': (t, l, s) async => pumpRider(
      t,
      profile(FakeAccount(profile: const RiderProfile(phone: '+201000000009'))),
      locale: l,
      scale: s,
      banner: false,
    ),
    'profile_no_phone': (t, l, s) async => pumpRider(
      t,
      profile(FakeAccount(profile: const RiderProfile(name: 'Mona Ali'))),
      locale: l,
      scale: s,
      banner: false,
    ),
    'profile_no_support': (t, l, s) async => pumpRider(
      t,
      profile(FakeAccount(), version: null),
      locale: l,
      scale: s,
      banner: false,
    ),
    'profile_error': (t, l, s) async => pumpRider(
      t,
      profile(FakeAccount(loadFails: true)),
      locale: l,
      scale: s,
      banner: false,
    ),
    'logout_dialog': (t, l, s) async {
      await pumpRider(
        t,
        profile(FakeAccount()),
        locale: l,
        scale: s,
        banner: false,
      );
      await t.tap(find.byIcon(Icons.logout_rounded));
      await t.pumpAndSettle();
    },
    'logout_blocked': (t, l, s) async {
      await pumpRider(
        t,
        profile(
          FakeAccount(),
          orders: FakeOrders([
            payload([card()], hasActivePart: true),
          ]),
        ),
        locale: l,
        scale: s,
        banner: false,
      );
      await t.tap(find.byIcon(Icons.logout_rounded));
      await t.pumpAndSettle();
    },
    'home_online': (t, l, s) async => pumpRider(
      t,
      riderHome(
        FakeAccount(online: true),
        FakeOrders([
          payload([card()], hasActivePart: true),
        ]),
      ),
      locale: l,
      scale: s,
      banner: false,
    ),
    'offline_dialog': (t, l, s) async {
      await pumpRider(
        t,
        riderHome(
          FakeAccount(online: true),
          FakeOrders([payload([], hasActivePart: false)]),
        ),
        locale: l,
        scale: s,
        banner: false,
      );
      await t.tap(find.byIcon(Icons.check_circle));
      await t.pumpAndSettle();
    },
    'offline_refusal': (t, l, s) async {
      final a = FakeAccount(online: true)
        ..nextWrite = const RiderRefusal(RiderRefusalCode.activePart);
      await pumpRider(
        t,
        riderHome(
          a,
          FakeOrders([
            payload([card()], hasActivePart: true),
          ]),
        ),
        locale: l,
        scale: s,
        banner: false,
      );
      await t.tap(find.byIcon(Icons.check_circle));
      await t.pumpAndSettle();
    },
    'deletion_sent': (t, l, s) async {
      // the one sentence with a phone number inside it
      await pumpRider(
        t,
        RiderDeletionScreen(
          account: FakeAccount(),
          canCallSupport: false,
          phone: '+201000000009',
        ),
        locale: l,
        scale: s,
        banner: false,
      );
      await t.tap(find.byType(FilledButton));
      await t.pumpAndSettle();
    },
    'no_rider_row': (t, l, s) async {
      // the server read says there is no riders row: banner on load, no pill
      final a = FakeAccount()..hasRiderRow = false;
      await pumpRider(
        t,
        riderHome(a, FakeOrders([payload([], hasActivePart: false)])),
        locale: l,
        scale: s,
        banner: false,
      );
    },
  };

  group('rider wave 1 frames', skip: !_frames, () {
    for (final entry in cases.entries) {
      for (final lang in locales.entries) {
        for (final scale in scales.entries) {
          final name = 'rider_${entry.key}_${lang.key}_${scale.key}';
          testWidgets(name, (t) async {
            await entry.value(t, lang.value, scale.value);
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile('goldens/$name.png'),
            );
            await t.pumpWidget(const SizedBox());
          });
        }
      }
    }
  });
}
