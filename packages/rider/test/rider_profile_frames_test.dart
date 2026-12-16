import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_deletion_screen.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_account.dart';
import 'support/fake_shift.dart';
import 'support/fake_orders.dart';
import 'support/money_frames.dart';
import 'support/profile_frame.dart';

/// The Wave 1 frames (spec section 9): English and Arabic at text scale 1.0
/// and 1.3. The baselines in goldens/ are committed and CI runs this file with
/// the define on, so a pixel change fails the build.
///
/// Twenty-one cases, 74 frames. Seventeen of them render in both locales at
/// both scales, 17 x 2 x 2 = 68: the thirteen older cases,
/// order_cancelled_underneath, and the three money states 0101 can send
/// (cash_fee_collected, cash_zero, cash_fee_open). profile_ar_name (an Arabic
/// name with a Latin surname, and the initials the app derives from it) renders
/// only in Arabic, at both scales, 2 more. order_cancelled_scrolled (what sits
/// below the fold at the larger text) renders in both locales but only at 1.3,
/// 2 more. cash_note_scrolled (the note under the fee, past the pinned bar)
/// renders once, Arabic at 1.3. order_server_total (a total the server would
/// not send, which is what proves the headline is read) renders once, English
/// at 1.0.
/// 68 + 2 + 2 + 1 + 1 = 74, and the CI step asserts that number.
///
/// Locally the group is skipped unless asked for, because it needs the brand
/// fonts. Refresh the baselines with
///   flutter test test/rider_profile_frames_test.dart --update-goldens \
///     --dart-define=RIDER_FRAMES=true
const _frames = bool.fromEnvironment('RIDER_FRAMES');

void main() {
  setUpAll(loadBrandFonts);

  final locales = {'en': const Locale('en'), 'ar': const Locale('ar')};
  final scales = {'1_0': 1.0, '1_3': 1.3};

  // An order screen built from a card payload. Every case below that shows the
  // order screen goes through this, so a new money state is one line and the
  // fixture stays the only thing that differs between them.
  Widget orderScreen(Map<String, dynamic> c, {RiderOrderActions? actions}) =>
      RiderOrderScreen(
        order: RiderOrder.fromJson(c),
        actions: actions ?? FakeActions([c]),
        onCall: (_) {},
      );

  Future<void> frameOrder(
    WidgetTester t,
    Locale l,
    double s,
    Map<String, dynamic> c, {
    RiderOrderActions? actions,
  }) => pumpRider(
    t,
    orderScreen(c, actions: actions),
    locale: l,
    scale: s,
    banner: false,
  );

  final cases = <String, Future<void> Function(WidgetTester, Locale, double)>{
    'profile_full': (t, l, s) async => pumpRider(
      t,
      profileFrame(
        FakeAccount(support: const RiderSupport(whatsapp: '201000000001')),
        call: true,
      ),
      locale: l,
      scale: s,
      banner: false,
    ),
    'profile_no_name': (t, l, s) async => pumpRider(
      t,
      profileFrame(
        FakeAccount(profile: const RiderProfile(phone: '+201000000009')),
      ),
      locale: l,
      scale: s,
      banner: false,
    ),
    'profile_no_phone': (t, l, s) async => pumpRider(
      t,
      profileFrame(FakeAccount(profile: const RiderProfile(name: 'Mona Ali'))),
      locale: l,
      scale: s,
      banner: false,
    ),
    'profile_no_support': (t, l, s) async => pumpRider(
      t,
      profileFrame(FakeAccount(), version: null),
      locale: l,
      scale: s,
      banner: false,
    ),
    'profile_error': (t, l, s) async => pumpRider(
      t,
      profileFrame(FakeAccount(loadFails: true)),
      locale: l,
      scale: s,
      banner: false,
    ),
    'logout_dialog': (t, l, s) async {
      await pumpRider(
        t,
        profileFrame(FakeAccount()),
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
        profileFrame(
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
    // The fee is not written yet, so the server sends no total: the card says
    // the food cash and where the fee goes instead of a number that does not
    // exist yet. This is its own state, not a variant of home_online, and it
    // is the one the rider reads at the door.
    'home_feeopen': (t, l, s) async => pumpRider(
      t,
      riderHome(
        FakeAccount(online: true),
        FakeOrders([
          payload([card(totalUnknown: true)], hasActivePart: true),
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
      final a = FakeAccount();
      await pumpRider(
        t,
        riderHome(
          a,
          FakeOrders([payload([], hasActivePart: false)]),
          shifts: FakeShifts(
            shift: FakeShifts.open(hasRiderRow: false, online: false),
          ),
        ),
        locale: l,
        scale: s,
        banner: false,
      );
    },
    // The order this rider already picked up is cancelled underneath him. The
    // screen holds the order it loaded, so nothing on it changes until he taps
    // the step; the server refuses and this line is the only place the app
    // tells him. The order e2e proves the part leaves his queue and moves no
    // money, and this is the half he can see: he still holds the food, and the
    // cash and the live step are still on the screen under the refusal.
    'order_cancelled_underneath': (t, l, s) async {
      await frameOrder(
        t,
        l,
        s,
        card(status: 'picked_up'),
        actions: FakeActions([const WrongStepException()]),
      );
      await t.tap(find.byType(AppButton).last);
      await t.pumpAndSettle();
    },
    // The refusal control in the state it exists for: the rider has the food
    // and is at the door, and nothing has gone wrong yet. The frame above shows
    // the same control where it must not be drawn (a bag cancelled underneath
    // him); this one shows where it belongs, in both languages and at both
    // scales, because a control with a frame only in its broken state is a
    // control nobody looked at.
    'order_refuse_action': (t, l, s) async {
      await frameOrder(t, l, s, card(status: 'picked_up'));
      // To the end of the list, where the control sits under the items card:
      // the drag clamps, so the frame does not depend on how far a finger moved.
      await t.drag(find.byType(ListView), const Offset(0, -600));
      await t.pumpAndSettle();
    },
    // The same state one scroll down, where the fee lines live. At 1.3 the cash
    // card is taller than the viewport, so the unscrolled frame stops at the
    // big figure and the two lines that explain it are below the fold: a
    // reader of the frame cannot tell whether they are there at all. Scrolling
    // the list in the test changes nothing on the screen, and it shows what the
    // rider sees when he scrolls. At 1.0 the card already fits, so the same
    // case there would be a pixel-for-pixel copy of the frame above; it runs
    // only where the overflow exists.
    'order_cancelled_scrolled': (t, l, s) async {
      await frameOrder(
        t,
        l,
        s,
        card(status: 'picked_up'),
        actions: FakeActions([const WrongStepException()]),
      );
      await t.tap(find.byType(AppButton).last);
      await t.pumpAndSettle();
      // To the end of the list: the drag clamps there, so the frame does not
      // depend on how far a finger happened to move.
      await t.drag(find.byType(ListView), const Offset(0, -600));
      await t.pumpAndSettle();
    },
    // The probe that proves the headline is read rather than recomputed: 200
    // EGP under a 185 order with a 31.25 fee. 0101 cannot send that number, and
    // that is the point: a total the client could derive from its own lines
    // cannot tell reading from recomputing apart. So this is not a state a
    // rider is ever in. One frame, English at 1.0: which number is printed does
    // not depend on direction or text scale.
    'order_server_total': (t, l, s) async =>
        frameOrder(t, l, s, card(totalPiasters: 20000)),
    // The money states 0101's rider_card_json can send, and the note under the
    // fee once the card is scrolled: they live in support/money_frames.dart to
    // keep this file under the line cap.
    ...moneyCases(frameOrder),
    // A name in Arabic, and the initials the header derives from it. These are
    // the two places on this screen where the content's script decides the
    // rendering, and every other case here uses a Latin fixture, so without
    // this one no Arabic baseline can catch a name-direction regression.
    //
    // The surname is Latin on purpose. A name that is entirely Arabic renders
    // the same whatever the paragraph direction: forcing this row to LTR was
    // tried against a pure Arabic name and left every pixel identical. A Latin
    // run beside an Arabic one is what makes direction decide the layout, and
    // it is how Egyptian riders write their names.
    'profile_ar_name': (t, l, s) async => pumpRider(
      t,
      profileFrame(
        FakeAccount(
          profile: const RiderProfile(name: 'منى Ali', phone: '+201000000009'),
        ),
      ),
      locale: l,
      scale: s,
      banner: false,
    ),
  };

  // Cases that only make sense in one locale: profile_ar_name is the Arabic
  // name, and cash_note_scrolled is the Arabic money card at the larger text,
  // so they render in Arabic and nowhere else.
  const arabicOnly = {'profile_ar_name', 'cash_note_scrolled'};

  // Cases that only make sense at one scale: order_cancelled_scrolled and
  // cash_note_scrolled show what is below the fold, and at 1.0 the content
  // already fits.
  const thirteenOnly = {
    'order_cancelled_scrolled',
    'cash_note_scrolled',
    'order_refuse_action',
  };

  // Cases that render exactly once: order_server_total is about which number
  // is printed, which direction and scale do not change, and the payload it
  // prints is one the server would not send.
  const singleFrame = {'order_server_total'};

  group('rider wave 1 frames', skip: !_frames, () {
    for (final entry in cases.entries) {
      for (final lang in locales.entries) {
        if (arabicOnly.contains(entry.key) && lang.key != 'ar') continue;
        if (singleFrame.contains(entry.key) && lang.key != 'en') continue;
        for (final scale in scales.entries) {
          if (thirteenOnly.contains(entry.key) && scale.key != '1_3') continue;
          if (singleFrame.contains(entry.key) && scale.key != '1_0') continue;
          final name = 'rider_${entry.key}_${lang.key}_${scale.key}';
          testWidgets(name, (t) async {
            await entry.value(t, lang.value, scale.value);
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile('goldens/$name.png'),
            );
            frameRan('rider wave 1 frames $name');
            await t.pumpWidget(const SizedBox());
          });
        }
      }
    }
  });
}
