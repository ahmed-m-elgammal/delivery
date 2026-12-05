import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_profile_view_model.dart';

import 'support/fake_account.dart';
import 'support/fake_orders.dart';

/// The three-valued "unfinished" answer. Null (not known) must never collapse
/// to false, and a failed read must never turn a known answer into a new one.
void main() {
  RiderProfileViewModel profile(List<Object> steps) => RiderProfileViewModel(
    services: servicesFor(FakeAccount()),
    orders: FakeOrders(steps),
  );

  group('RiderOrdersSnapshot.unfinished', () {
    // Built directly, not through fromJson: fromJson refuses a payload without
    // has_active_part. Null here is what a snapshot built without the field
    // carries, and what a failed read leaves the view model holding.
    RiderOrdersSnapshot snap(List<Map<String, dynamic>> o, {bool? server}) =>
        RiderOrdersSnapshot(
          orders: [for (final j in o) RiderOrder.fromJson(j)],
          hasActivePart: server,
          serverTime: DateTime.utc(2026, 12, 5, 10),
        );

    test('all six combinations', () {
      expect(snap([], server: true).unfinished, isTrue);
      expect(snap([], server: false).unfinished, isFalse);
      expect(snap([], server: null).unfinished, isNull);
      expect(snap([card()], server: true).unfinished, isTrue);
      expect(snap([card()], server: false).unfinished, isFalse);
      expect(snap([card()], server: null).unfinished, isTrue);
    });

    test('null is never false', () {
      expect(snap([]).unfinished, isNot(isFalse));
      expect(snap([]).hasActivePart, isNull);
    });

    test('a non-bool has_active_part is a failed read, not a silent false', () {
      final json = payload([])..['has_active_part'] = 'yes';
      expect(() => RiderOrdersSnapshot.fromJson(json), throwsA(isA<Object>()));
    });

    test('a payload without the field is refused, never read as "nothing '
        'hidden"', () {
      // the server sends it (0100); a payload that leaves it out is a broken
      // read, so it can never come back as a quiet false
      expect(
        () => RiderOrdersSnapshot.fromJson(payload([])),
        throwsFormatException,
      );
      expect(
        () => RiderOrdersSnapshot.fromJson(payload([card()])),
        throwsFormatException,
      );
    });
  });

  group('profile: the log-out question', () {
    test('a payload without the field is unknown, not "no hidden orders"',
        () async {
      final v = profile([payload([])]);
      expect(await v.hasUnfinished(), isNull);
      expect(v.unfinishedIsHidden, isFalse);
    });

    test('server true with an empty list is unfinished AND hidden', () async {
      final v = profile([payload([], hasActivePart: true)]);
      expect(await v.hasUnfinished(), isTrue);
      expect(v.unfinishedIsHidden, isTrue);
    });

    test('server true with a visible order is not "hidden"', () async {
      final v = profile([payload([card()], hasActivePart: true)]);
      expect(await v.hasUnfinished(), isTrue);
      expect(v.unfinishedIsHidden, isFalse);
    });

    test('server false with an empty list lets log out through', () async {
      final v = profile([payload([], hasActivePart: false)]);
      expect(await v.hasUnfinished(), isFalse);
    });

    test('a failed read keeps the last known answer', () async {
      final v = profile([
        payload([card()], hasActivePart: true),
        Exception('x'),
      ]);
      expect(await v.hasUnfinished(), isTrue);
      expect(await v.hasUnfinished(), isTrue);
    });

    test('a failed first read is unknown, not false', () async {
      final v = profile([Exception('x')]);
      expect(await v.hasUnfinished(), isNull);
    });

    test('a later read replaces an earlier one, hidden flag included', () async {
      final v = profile([
        payload([], hasActivePart: true),
        payload([], hasActivePart: false),
      ]);
      expect(await v.hasUnfinished(), isTrue);
      expect(v.unfinishedIsHidden, isTrue);
      expect(await v.hasUnfinished(), isFalse);
      expect(v.unfinishedIsHidden, isFalse);
    });
  });
}
