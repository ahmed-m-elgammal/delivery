import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_pool.dart';

/// Pool frames: several orders with a long vendor name and a two-vendor cart,
/// the empty pool while online, and a card at the cap. Written with
///   flutter test test/rider_pool_frames_test.dart --update-goldens \
///     --dart-define=RIDER_POOL_FRAMES=true
/// Behind its own define so the normal gate skips it.
const _frames = bool.fromEnvironment('RIDER_POOL_FRAMES');

void main() {
  setUpAll(loadBrandFonts);
  final locales = {'en': const Locale('en'), 'ar': const Locale('ar')};
  final scales = {'1_0': 1.0, '1_3': 1.3};
  final longVendor = poolVendor(
    en: 'The Nile Grill and Seafood Restaurant, Zamalek Branch, Corniche',
    ar: 'مطعم وكافيه النيل للأسماك والمشويات، فرع الزمالك الجديدة',
  );

  Widget section(FakePool p) => Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: RiderPoolSection(pool: p, onClaimed: () async {}),
    ),
  );

  final cases = <String, Widget Function()>{
    'list': () => section(FakePool([
      poolPayload(orders: [
        poolCard(),
        poolCard(
          id: 'o2',
          number: 'MK-4822',
          vendors: [longVendor, poolVendor(en: 'Cairo Sweets', ar: 'حلويات القاهرة')],
          distance: 2400,
          items: 5,
          foodCash: 24500,
        ),
        poolCard(id: 'o3', number: 'MK-4823', distance: null, foodCash: 7500),
      ]),
    ])),
    'empty': () => section(FakePool([poolPayload(orders: [])])),
    'at_cap': () => section(FakePool([
      poolPayload(active: 1, max: 1, orders: [
        poolCard(vendors: [longVendor], distance: 11800, items: 6, foodCash: 46300),
      ]),
    ])),
  };

  for (final c in cases.entries) {
    for (final l in locales.entries) {
      for (final s in scales.entries) {
        testWidgets('pool ${c.key} ${l.key} ${s.key}', (t) async {
          await pumpRider(t, c.value(), locale: l.value, scale: s.value, banner: false);
          await t.pumpAndSettle();
          await expectLater(
            find.byType(RiderPoolSection),
            matchesGoldenFile('goldens/rider_pool_${c.key}_${l.key}_${s.key}.png'),
          );
          await t.pumpWidget(const SizedBox());
        }, skip: !_frames);
      }
    }
  }
}
